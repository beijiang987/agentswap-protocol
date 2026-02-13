// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/proxy/Clones.sol";
import "./AgentAccount.sol";
import "./interfaces/IAgentRegistry.sol";

/**
 * @title AgentAccountFactory
 * @notice Agent 账户工厂合约
 * @dev 使用 CREATE2 和 Clones 创建可预测地址的 AgentAccount
 */
contract AgentAccountFactory is Ownable {
    using Clones for address;

    // ============ 状态变量 ============

    /// @notice AgentAccount 实现合约地址
    address public immutable accountImplementation;

    /// @notice AgentRegistry 合约地址
    IAgentRegistry public agentRegistry;

    /// @notice Chainlink 价格喂价地址
    address public priceFeed;

    /// @notice agentTokenId => account 地址映射
    mapping(uint256 => address) public agentToAccount;

    /// @notice account => agentTokenId 映射
    mapping(address => uint256) public accountToAgent;

    /// @notice 已创建的账户数量
    uint256 public totalAccounts;

    // ============ 事件 ============

    event AccountCreated(
        address indexed account,
        address indexed owner,
        address indexed agent,
        uint256 agentTokenId
    );

    // ============ 错误定义 ============

    error ZeroAddress();
    error AgentNotRegistered();
    error AccountAlreadyExists();
    error InvalidAgent();

    // ============ 构造函数 ============

    constructor(address _registry, address _priceFeed) Ownable(msg.sender) {
        // 部署实现合约
        accountImplementation = address(new AgentAccount());

        if (_registry != address(0)) {
            agentRegistry = IAgentRegistry(_registry);
        }
        priceFeed = _priceFeed;
    }

    // ============ 外部函数 ============

    /**
     * @notice 创建新的 Agent 账户
     * @param _owner 账户拥有者
     * @param _agent 授权的 Agent 地址
     * @param _agentTokenId Agent 在 AgentRegistry 中的 tokenId
     * @param _perTxLimit 单笔交易限额（USD，8位精度），0 表示使用默认值
     * @param _dailyLimit 每日交易限额（USD，8位精度），0 表示使用默认值
     * @param _allowedTokens 允许交易的 token 白名单
     * @param _additionalAgents 额外授权的 agent 地址（如 StrategyEngine）
     * @return account 新创建的账户地址
     */
    function createAccount(
        address _owner,
        address _agent,
        uint256 _agentTokenId,
        uint256 _perTxLimit,
        uint256 _dailyLimit,
        address[] calldata _allowedTokens,
        address[] calldata _additionalAgents
    ) external returns (address account) {
        if (_owner == address(0)) revert ZeroAddress();

        // 验证 Agent 是否已注册（如果提供了 tokenId）
        if (_agentTokenId > 0) {
            if (address(agentRegistry) == address(0)) revert ZeroAddress();
            if (!agentRegistry.isRegisteredAgent(_agentTokenId)) {
                revert AgentNotRegistered();
            }

            // 检查是否已有账户
            if (agentToAccount[_agentTokenId] != address(0)) {
                revert AccountAlreadyExists();
            }
        }

        // 使用 CREATE2 创建可预测地址的克隆
        bytes32 salt = keccak256(abi.encodePacked(_owner, _agentTokenId, totalAccounts));
        account = accountImplementation.cloneDeterministic(salt);

        // 初始化账户（一次性设置所有配置）
        AgentAccount(payable(account)).initialize(
            _owner,
            _agent,
            _agentTokenId,
            _perTxLimit,
            _dailyLimit,
            _allowedTokens,
            _additionalAgents
        );

        // 设置外部合约（使用 initializeExternalContracts，只能调用一次）
        AgentAccount(payable(account)).initializeExternalContracts(
            address(agentRegistry),
            priceFeed
        );

        // 记录映射
        if (_agentTokenId > 0) {
            agentToAccount[_agentTokenId] = account;
            accountToAgent[account] = _agentTokenId;
        }

        totalAccounts++;

        emit AccountCreated(account, _owner, _agent, _agentTokenId);
    }

    /**
     * @notice 预测账户地址
     * @param _owner 账户拥有者
     * @param _agentTokenId Agent tokenId
     * @param nonce 用于预测的 nonce（使用当前 totalAccounts）
     * @return 预测的账户地址
     */
    function predictAccountAddress(
        address _owner,
        uint256 _agentTokenId,
        uint256 nonce
    ) external view returns (address) {
        bytes32 salt = keccak256(abi.encodePacked(_owner, _agentTokenId, nonce));
        return accountImplementation.predictDeterministicAddress(salt, address(this));
    }

    /**
     * @notice 获取 Agent 对应的账户地址
     * @param _agentTokenId Agent tokenId
     * @return 账户地址
     */
    function getAccountByAgent(uint256 _agentTokenId) external view returns (address) {
        return agentToAccount[_agentTokenId];
    }

    /**
     * @notice 获取账户对应的 Agent tokenId
     * @param account 账户地址
     * @return Agent tokenId
     */
    function getAgentByAccount(address account) external view returns (uint256) {
        return accountToAgent[account];
    }

    // ============ 管理函数 ============

    /**
     * @notice 更新 AgentRegistry 地址
     */
    function setAgentRegistry(address _registry) external onlyOwner {
        agentRegistry = IAgentRegistry(_registry);
    }

    /**
     * @notice 更新价格喂价地址
     */
    function setPriceFeed(address _priceFeed) external onlyOwner {
        priceFeed = _priceFeed;
    }
}
