// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IAgentAccount
 * @notice AI Agent 链上账户接口（基于 ERC-4337 SimpleAccount 模式）
 */
interface IAgentAccount {
    // ============ 事件 ============

    /// @notice Agent 授权变更事件
    event AgentAuthorized(address indexed agent, bool authorized);

    /// @notice 交易限额变更事件
    event LimitsUpdated(uint256 perTxLimit, uint256 dailyLimit);

    /// @notice Token 白名单变更事件
    event TokenWhitelistUpdated(address indexed token, bool allowed);

    /// @notice 交易执行事件
    event Executed(address indexed target, uint256 value, bytes data, bool success);

    /// @notice 紧急提取事件
    event EmergencyWithdraw(address indexed token, uint256 amount, address indexed to);

    // ============ 函数 ============

    /// @notice 初始化账户
    /// @param _owner 账户拥有者
    /// @param _agent 授权的 Agent 地址
    /// @param _agentTokenId Agent 在 AgentRegistry 中的 tokenId
    /// @param _perTxLimit 单笔交易限额（USD，8位精度），0 表示使用默认值
    /// @param _dailyLimit 每日交易限额（USD，8位精度），0 表示使用默认值
    /// @param _tokenWhitelist 允许交易的 token 白名单
    /// @param _additionalAgents 额外授权的 agent 地址（如 StrategyEngine）
    function initialize(
        address _owner,
        address _agent,
        uint256 _agentTokenId,
        uint256 _perTxLimit,
        uint256 _dailyLimit,
        address[] calldata _tokenWhitelist,
        address[] calldata _additionalAgents
    ) external;

    /// @notice 执行交易
    /// @param target 目标合约地址
    /// @param value ETH 数量
    /// @param data 调用数据
    /// @return success 是否成功
    /// @return result 返回数据
    function execute(address target, uint256 value, bytes calldata data)
        external
        returns (bool success, bytes memory result);

    /// @notice 批量执行交易
    /// @param targets 目标合约地址数组
    /// @param values ETH 数量数组
    /// @param datas 调用数据数组
    function executeBatch(
        address[] calldata targets,
        uint256[] calldata values,
        bytes[] calldata datas
    ) external;

    /// @notice 设置 Agent 授权状态
    /// @param _agent Agent 地址
    /// @param authorized 是否授权
    function setAgentAuthorization(address _agent, bool authorized) external;

    /// @notice 更新交易限额
    /// @param perTxLimit 单笔交易限额（USD，8位精度）
    /// @param dailyLimit 每日交易限额（USD，8位精度）
    function updateLimits(uint256 perTxLimit, uint256 dailyLimit) external;

    /// @notice 更新 Token 白名单
    /// @param token Token 地址
    /// @param allowed 是否允许交易
    function updateTokenWhitelist(address token, bool allowed) external;

    /// @notice 批量更新 Token 白名单
    /// @param tokens Token 地址数组
    /// @param allowed 是否允许交易
    function batchUpdateTokenWhitelist(address[] calldata tokens, bool allowed) external;

    /// @notice 紧急提取 ETH
    /// @param amount 提取金额
    /// @param to 接收地址
    function emergencyWithdrawETH(uint256 amount, address payable to) external;

    /// @notice 紧急提取 Token
    /// @param token Token 地址
    /// @param amount 提取金额
    /// @param to 接收地址
    function emergencyWithdrawToken(address token, uint256 amount, address to) external;

    // ============ 查询函数 ============

    /// @notice 获取账户拥有者
    function owner() external view returns (address);

    /// @notice 获取关联的 Agent tokenId
    function agentTokenId() external view returns (uint256);

    /// @notice 检查地址是否是授权的 Agent
    function isAuthorizedAgent(address _agent) external view returns (bool);

    /// @notice 获取单笔交易限额（USD）
    function perTxLimitUSD() external view returns (uint256);

    /// @notice 获取每日交易限额（USD）
    function dailyLimitUSD() external view returns (uint256);

    /// @notice 获取今日已使用额度（USD）
    function dailyUsedUSD() external view returns (uint256);

    /// @notice 检查 Token 是否在白名单中
    function isTokenAllowed(address token) external view returns (bool);
}
