// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "./interfaces/IAgentAccount.sol";
import "./interfaces/IAgentRegistry.sol";
import "./interfaces/external/AggregatorV3Interface.sol";

/**
 * @title AgentAccount
 * @notice AI Agent 链上账户（基于 ERC-4337 SimpleAccount 模式）
 * @dev 每个 Agent 一个 AA 钱包，支持权限管理、交易限额、Token 白名单
 */
contract AgentAccount is IAgentAccount, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ============ 状态变量 ============

    /// @notice 账户拥有者
    address public override owner;

    /// @notice 关联的 Agent tokenId
    uint256 public override agentTokenId;

    /// @notice AgentRegistry 合约地址
    IAgentRegistry public agentRegistry;

    /// @notice Chainlink ETH/USD 价格喂价地址
    AggregatorV3Interface public priceFeed;

    /// @notice 授权的 Agent 地址映射
    mapping(address => bool) private _authorizedAgents;

    /// @notice Token 白名单
    mapping(address => bool) private _allowedTokens;

    /// @notice 白名单 token 数量（用于判断白名单是否启用）
    uint256 private _allowedTokenCount;

    /// @notice 单笔交易限额（USD，8位精度）
    uint256 public override perTxLimitUSD;

    /// @notice 每日交易限额（USD，8位精度）
    uint256 public override dailyLimitUSD;

    /// @notice 每日已使用额度
    mapping(uint256 => uint256) private _dailyUsed; // day => amount

    /// @notice 是否已初始化
    bool private _initialized;

    /// @notice 初始化者地址（Factory）
    address private _initializer;

    // ============ 错误定义 ============

    error AlreadyInitialized();
    error NotOwner();
    error NotAuthorized();
    error ExceedsPerTxLimit();
    error ExceedsDailyLimit();
    error TokenNotAllowed();
    error InvalidAgent();
    error ZeroAddress();
    error TransferFailed();
    error StalePrice();
    error InvalidPrice();
    error ArrayLengthMismatch();

    // ============ 修饰符 ============

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    modifier onlyAuthorized() {
        if (msg.sender != owner && !_authorizedAgents[msg.sender]) {
            revert NotAuthorized();
        }
        _;
    }

    // ============ 构造函数 ============

    constructor() {
        // 禁止直接使用实现合约
        _initialized = true;
    }

    // ============ 初始化函数 ============

    /**
     * @notice 初始化账户（由 Factory 调用）
     * @param _owner 账户拥有者
     * @param _agent 授权的 Agent 地址
     * @param _agentTokenId Agent 在 AgentRegistry 中的 tokenId
     * @param _perTxLimit 单笔交易限额（USD，8位精度），0 表示使用默认值
     * @param _dailyLimit 每日交易限额（USD，8位精度），0 表示使用默认值
     * @param _tokenWhitelist 允许交易的 token 白名单
     * @param _additionalAgents 额外授权的 agent 地址（如 StrategyEngine）
     */
    function initialize(
        address _owner,
        address _agent,
        uint256 _agentTokenId,
        uint256 _perTxLimit,
        uint256 _dailyLimit,
        address[] calldata _tokenWhitelist,
        address[] calldata _additionalAgents
    ) external override {
        if (_initialized) revert AlreadyInitialized();
        if (_owner == address(0)) revert ZeroAddress();

        _initialized = true;
        _initializer = msg.sender; // 记录 Factory 地址
        owner = _owner;
        agentTokenId = _agentTokenId;

        // 授权主 Agent
        if (_agent != address(0)) {
            _authorizedAgents[_agent] = true;
            emit AgentAuthorized(_agent, true);
        }

        // 授权额外的 Agents（如 StrategyEngine）
        for (uint256 i = 0; i < _additionalAgents.length; i++) {
            if (_additionalAgents[i] != address(0)) {
                _authorizedAgents[_additionalAgents[i]] = true;
                emit AgentAuthorized(_additionalAgents[i], true);
            }
        }

        // 设置限额（0 表示使用默认值）
        perTxLimitUSD = _perTxLimit > 0 ? _perTxLimit : 1000 * 1e8;
        dailyLimitUSD = _dailyLimit > 0 ? _dailyLimit : 10000 * 1e8;
        emit LimitsUpdated(perTxLimitUSD, dailyLimitUSD);

        // 设置 token 白名单
        for (uint256 i = 0; i < _tokenWhitelist.length; i++) {
            if (_tokenWhitelist[i] != address(0)) {
                _allowedTokens[_tokenWhitelist[i]] = true;
                _allowedTokenCount++;
                emit TokenWhitelistUpdated(_tokenWhitelist[i], true);
            }
        }
    }

    /// @notice 只有初始化者可以调用
    error NotInitializer();

    /**
     * @notice 初始化外部合约地址（由 Factory 调用，只能调用一次）
     * @param _registry AgentRegistry 地址
     * @param _priceFeed Chainlink 价格喂价地址
     * @dev 只有 Factory（initialize 的调用者）可以调用此函数
     */
    function initializeExternalContracts(address _registry, address _priceFeed) external {
        // 只有 Factory 可以调用
        if (msg.sender != _initializer) revert NotInitializer();

        // 只有在外部合约未设置时才能调用
        require(address(agentRegistry) == address(0) && address(priceFeed) == address(0), "Already set");

        if (_registry != address(0)) {
            agentRegistry = IAgentRegistry(_registry);
        }
        if (_priceFeed != address(0)) {
            priceFeed = AggregatorV3Interface(_priceFeed);
        }
    }

    /**
     * @notice 更新外部合约地址（仅 owner 可调用）
     * @param _registry AgentRegistry 地址
     * @param _priceFeed Chainlink 价格喂价地址
     */
    function setExternalContracts(address _registry, address _priceFeed) external onlyOwner {
        if (_registry != address(0)) {
            agentRegistry = IAgentRegistry(_registry);
        }
        if (_priceFeed != address(0)) {
            priceFeed = AggregatorV3Interface(_priceFeed);
        }
    }

    // ============ 执行函数 ============

    /// @notice ERC20 函数选择器
    bytes4 private constant TRANSFER_SELECTOR = bytes4(keccak256("transfer(address,uint256)"));
    bytes4 private constant TRANSFER_FROM_SELECTOR = bytes4(keccak256("transferFrom(address,address,uint256)"));
    bytes4 private constant APPROVE_SELECTOR = bytes4(keccak256("approve(address,uint256)"));

    /**
     * @notice 执行交易
     * @param target 目标合约地址
     * @param value ETH 数量
     * @param data 调用数据
     * @dev 如果启用了 token 白名单，会检查 ERC20 操作的目标地址
     */
    function execute(address target, uint256 value, bytes calldata data)
        external
        override
        nonReentrant
        onlyAuthorized
        returns (bool success, bytes memory result)
    {
        // 如果是 Agent 调用（非 owner），需要检查限额和白名单
        if (msg.sender != owner) {
            _checkAndUpdateLimits(value);
            // 检查 token 白名单（仅当白名单已启用时）
            _checkTokenWhitelist(target, data);
        }

        // 执行调用
        (success, result) = target.call{value: value}(data);

        emit Executed(target, value, data, success);
    }

    /**
     * @notice 批量执行交易
     */
    function executeBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata datas
    ) external override nonReentrant onlyAuthorized {
        if (targets.length != values.length || targets.length != datas.length) {
            revert ArrayLengthMismatch();
        }

        uint256 totalValue = 0;
        for (uint256 i = 0; i < values.length; i++) {
            totalValue += values[i];
        }

        // 如果是 Agent 调用，检查总限额
        if (msg.sender != owner) {
            _checkAndUpdateLimits(totalValue);
        }

        for (uint256 i = 0; i < targets.length; i++) {
            (bool success,) = targets[i].call{value: values[i]}(datas[i]);
            emit Executed(targets[i], values[i], datas[i], success);
        }
    }

    // ============ 权限管理 ============

    /**
     * @notice 设置 Agent 授权状态
     */
    function setAgentAuthorization(address _agent, bool authorized) external override onlyOwner {
        if (_agent == address(0)) revert ZeroAddress();
        _authorizedAgents[_agent] = authorized;
        emit AgentAuthorized(_agent, authorized);
    }

    /**
     * @notice 更新交易限额
     */
    function updateLimits(uint256 _perTxLimit, uint256 _dailyLimit) external override onlyOwner {
        perTxLimitUSD = _perTxLimit;
        dailyLimitUSD = _dailyLimit;
        emit LimitsUpdated(_perTxLimit, _dailyLimit);
    }

    /**
     * @notice 更新 Token 白名单
     * @dev 维护白名单计数器，用于判断白名单是否启用
     */
    function updateTokenWhitelist(address token, bool allowed) external override onlyOwner {
        if (token == address(0)) revert ZeroAddress();

        bool wasAllowed = _allowedTokens[token];
        _allowedTokens[token] = allowed;

        // 更新计数器
        if (allowed && !wasAllowed) {
            _allowedTokenCount++;
        } else if (!allowed && wasAllowed) {
            _allowedTokenCount--;
        }

        emit TokenWhitelistUpdated(token, allowed);
    }

    /**
     * @notice 批量更新 Token 白名单
     * @dev 维护白名单计数器，用于判断白名单是否启用
     */
    function batchUpdateTokenWhitelist(address[] calldata tokens, bool allowed) external override onlyOwner {
        for (uint256 i = 0; i < tokens.length; i++) {
            if (tokens[i] == address(0)) revert ZeroAddress();

            bool wasAllowed = _allowedTokens[tokens[i]];
            _allowedTokens[tokens[i]] = allowed;

            // 更新计数器
            if (allowed && !wasAllowed) {
                _allowedTokenCount++;
            } else if (!allowed && wasAllowed) {
                _allowedTokenCount--;
            }

            emit TokenWhitelistUpdated(tokens[i], allowed);
        }
    }

    // ============ 紧急提取 ============

    /**
     * @notice 紧急提取 ETH（仅 owner）
     */
    function emergencyWithdrawETH(uint256 amount, address payable to) external override onlyOwner nonReentrant {
        if (to == address(0)) revert ZeroAddress();

        (bool success,) = to.call{value: amount}("");
        if (!success) revert TransferFailed();

        emit EmergencyWithdraw(address(0), amount, to);
    }

    /**
     * @notice 紧急提取 Token（仅 owner）
     */
    function emergencyWithdrawToken(address token, uint256 amount, address to) external override onlyOwner nonReentrant {
        if (to == address(0)) revert ZeroAddress();

        IERC20(token).safeTransfer(to, amount);

        emit EmergencyWithdraw(token, amount, to);
    }

    // ============ 查询函数 ============

    function isAuthorizedAgent(address _agent) external view override returns (bool) {
        return _authorizedAgents[_agent];
    }

    function isTokenAllowed(address token) external view override returns (bool) {
        return _allowedTokens[token];
    }

    function dailyUsedUSD() external view override returns (uint256) {
        uint256 today = block.timestamp / 86400;
        return _dailyUsed[today];
    }

    // ============ 内部函数 ============

    /**
     * @notice 检查并更新限额
     * @param ethValue ETH 数量
     */
    function _checkAndUpdateLimits(uint256 ethValue) internal {
        if (ethValue == 0) return;

        // 如果没有设置价格喂价，跳过限额检查
        if (address(priceFeed) == address(0)) return;

        // 获取 ETH 价格
        uint256 ethPriceUSD = _getETHPrice();

        // 计算 USD 价值（ethValue 是 18 位精度，ethPriceUSD 是 8 位精度）
        uint256 valueUSD = (ethValue * ethPriceUSD) / 1e18;

        // 检查单笔限额
        if (valueUSD > perTxLimitUSD) revert ExceedsPerTxLimit();

        // 检查并更新每日限额
        uint256 today = block.timestamp / 86400;
        uint256 newDailyUsed = _dailyUsed[today] + valueUSD;

        if (newDailyUsed > dailyLimitUSD) revert ExceedsDailyLimit();

        _dailyUsed[today] = newDailyUsed;
    }

    /**
     * @notice 检查 token 白名单
     * @param target 目标合约地址
     * @param data 调用数据
     * @dev 如果白名单启用且调用的是 ERC20 transfer/approve/transferFrom，检查 target 是否在白名单中
     */
    function _checkTokenWhitelist(address target, bytes calldata data) internal view {
        // 如果白名单为空（未启用），跳过检查
        if (_allowedTokenCount == 0) return;

        // 检查调用数据长度是否足够提取函数选择器
        if (data.length < 4) return;

        // 提取函数选择器
        bytes4 selector = bytes4(data[:4]);

        // 检查是否是 ERC20 token 操作
        if (selector == TRANSFER_SELECTOR ||
            selector == TRANSFER_FROM_SELECTOR ||
            selector == APPROVE_SELECTOR) {
            // 验证 target 在白名单中
            if (!_allowedTokens[target]) revert TokenNotAllowed();
        }
    }

    /**
     * @notice 获取 ETH/USD 价格
     * @return price 价格（8位精度）
     */
    function _getETHPrice() internal view returns (uint256) {
        (
            ,
            int256 answer,
            ,
            uint256 updatedAt,
        ) = priceFeed.latestRoundData();

        // 检查价格是否过期（1小时）
        if (block.timestamp - updatedAt > 3600) revert StalePrice();

        // 检查价格是否有效
        if (answer <= 0) revert InvalidPrice();

        return uint256(answer);
    }

    // ============ 接收 ETH ============

    receive() external payable {}
}
