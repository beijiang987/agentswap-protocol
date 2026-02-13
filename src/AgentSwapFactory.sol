// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "./AgentRegistry.sol";
import "./AgentAccountFactory.sol";
import "./AgentAccount.sol";
import "./interfaces/ISwapRouter.sol";

/**
 * @title AgentSwapFactory
 * @notice 总工厂合约 - 一键部署完整的 AgentSwap 账户
 * @dev 整合 AgentRegistry 和 AgentAccountFactory
 */
contract AgentSwapFactory is Ownable {
    // ============ 状态变量 ============

    /// @notice AgentRegistry 合约
    AgentRegistry public agentRegistry;

    /// @notice AgentAccountFactory 合约
    AgentAccountFactory public accountFactory;

    /// @notice StrategyEngine 合约地址（自动授权给新账户）
    address public strategyEngine;

    /// @notice SwapRouter 合约（创建账户后自动授权）
    ISwapRouter public swapRouter;

    /// @notice agentTokenId => account 地址映射
    mapping(uint256 => address) public agentToAccount;

    /// @notice account => agentTokenId 映射
    mapping(address => uint256) public accountToAgent;

    /// @notice 已创建的 AgentSwap 账户数量
    uint256 public totalAccounts;

    // ============ 事件 ============

    event AgentSwapAccountCreated(
        uint256 indexed agentTokenId,
        address indexed accountAddress,
        address indexed owner,
        address agent
    );

    // ============ 错误定义 ============

    error ZeroAddress();
    error AccountAlreadyExists();

    // ============ 构造函数 ============

    constructor(
        address _agentRegistry,
        address _accountFactory,
        address _strategyEngine,
        address _swapRouter
    ) Ownable(msg.sender) {
        if (_agentRegistry == address(0) || _accountFactory == address(0)) {
            revert ZeroAddress();
        }

        agentRegistry = AgentRegistry(_agentRegistry);
        accountFactory = AgentAccountFactory(_accountFactory);
        strategyEngine = _strategyEngine;
        swapRouter = ISwapRouter(_swapRouter);
    }

    // ============ 创建函数 ============

    /**
     * @notice 一键创建 AgentSwap 账户
     * @param metadataURI Agent 元数据 URI
     * @param agentAddress 授权的 Agent 地址
     * @param dailyLimit 每日交易限额（USD，8位精度），0 表示使用默认值
     * @param allowedTokens 允许交易的 token 列表
     * @return agentTokenId 新创建的 Agent tokenId
     * @return accountAddress 新创建的 AgentAccount 地址
     */
    function createAgentSwapAccount(
        string memory metadataURI,
        address agentAddress,
        uint256 dailyLimit,
        address[] memory allowedTokens
    ) external returns (uint256 agentTokenId, address accountAddress) {
        // 1. 注册 Agent，铸造身份 NFT
        agentTokenId = agentRegistry.registerAgent(metadataURI);

        // 将 NFT 转移给调用者
        agentRegistry.transferFrom(address(this), msg.sender, agentTokenId);

        // 2. 构建额外授权的 agents 数组（包含 StrategyEngine）
        address[] memory additionalAgents;
        if (strategyEngine != address(0)) {
            additionalAgents = new address[](1);
            additionalAgents[0] = strategyEngine;
        } else {
            additionalAgents = new address[](0);
        }

        // 3. 创建 AgentAccount（一次性设置所有配置）
        uint256 perTxLimit = dailyLimit > 0 ? dailyLimit / 10 : 0;
        accountAddress = accountFactory.createAccount(
            msg.sender,
            agentAddress,
            agentTokenId,
            perTxLimit,
            dailyLimit,
            allowedTokens,
            additionalAgents
        );

        // 4. 自动授权新账户到 SwapRouter
        if (address(swapRouter) != address(0)) {
            swapRouter.setAuthorizedCaller(accountAddress, true);
        }

        // 5. 记录映射
        agentToAccount[agentTokenId] = accountAddress;
        accountToAgent[accountAddress] = agentTokenId;
        totalAccounts++;

        emit AgentSwapAccountCreated(agentTokenId, accountAddress, msg.sender, agentAddress);
    }

    /**
     * @notice 为已有 Agent 创建账户
     * @param agentTokenId 已注册的 Agent tokenId
     * @param agentAddress 授权的 Agent 地址
     * @param dailyLimit 每日交易限额（USD，8位精度），0 表示使用默认值
     * @param allowedTokens 允许交易的 token 列表
     * @return accountAddress 新创建的 AgentAccount 地址
     */
    function createAccountForExistingAgent(
        uint256 agentTokenId,
        address agentAddress,
        uint256 dailyLimit,
        address[] memory allowedTokens
    ) external returns (address accountAddress) {
        // 验证调用者是 Agent 的 owner
        require(
            agentRegistry.ownerOf(agentTokenId) == msg.sender,
            "Not agent owner"
        );

        // 检查是否已有账户
        if (agentToAccount[agentTokenId] != address(0)) {
            revert AccountAlreadyExists();
        }

        // 构建额外授权的 agents 数组（包含 StrategyEngine）
        address[] memory additionalAgents;
        if (strategyEngine != address(0)) {
            additionalAgents = new address[](1);
            additionalAgents[0] = strategyEngine;
        } else {
            additionalAgents = new address[](0);
        }

        // 创建 AgentAccount（一次性设置所有配置）
        uint256 perTxLimit = dailyLimit > 0 ? dailyLimit / 10 : 0;
        accountAddress = accountFactory.createAccount(
            msg.sender,
            agentAddress,
            agentTokenId,
            perTxLimit,
            dailyLimit,
            allowedTokens,
            additionalAgents
        );

        // 自动授权新账户到 SwapRouter
        if (address(swapRouter) != address(0)) {
            swapRouter.setAuthorizedCaller(accountAddress, true);
        }

        // 记录映射
        agentToAccount[agentTokenId] = accountAddress;
        accountToAgent[accountAddress] = agentTokenId;
        totalAccounts++;

        emit AgentSwapAccountCreated(agentTokenId, accountAddress, msg.sender, agentAddress);
    }

    // ============ 查询函数 ============

    /**
     * @notice 通过 Agent tokenId 获取账户地址
     */
    function getAccountByAgent(uint256 agentTokenId) external view returns (address) {
        return agentToAccount[agentTokenId];
    }

    /**
     * @notice 通过账户地址获取 Agent tokenId
     */
    function getAgentByAccount(address accountAddress) external view returns (uint256) {
        return accountToAgent[accountAddress];
    }

    /**
     * @notice 获取完整的 AgentSwap 账户信息
     */
    function getAgentSwapAccountInfo(uint256 agentTokenId)
        external
        view
        returns (
            address accountAddress,
            address owner,
            string memory metadataURI,
            bool isActive,
            uint256 registeredAt
        )
    {
        accountAddress = agentToAccount[agentTokenId];

        IAgentRegistry.AgentInfo memory info = agentRegistry.getAgentInfo(agentTokenId);
        owner = info.owner;
        metadataURI = info.metadataURI;
        isActive = info.isActive;
        registeredAt = info.registeredAt;
    }

    // ============ 管理函数 ============

    /**
     * @notice 更新 AgentRegistry 地址
     */
    function setAgentRegistry(address _registry) external onlyOwner {
        if (_registry == address(0)) revert ZeroAddress();
        agentRegistry = AgentRegistry(_registry);
    }

    /**
     * @notice 更新 AgentAccountFactory 地址
     */
    function setAccountFactory(address _factory) external onlyOwner {
        if (_factory == address(0)) revert ZeroAddress();
        accountFactory = AgentAccountFactory(_factory);
    }

    /**
     * @notice 更新 StrategyEngine 地址
     */
    function setStrategyEngine(address _strategyEngine) external onlyOwner {
        strategyEngine = _strategyEngine;
    }

    /**
     * @notice 更新 SwapRouter 地址
     */
    function setSwapRouter(address _swapRouter) external onlyOwner {
        swapRouter = ISwapRouter(_swapRouter);
    }
}
