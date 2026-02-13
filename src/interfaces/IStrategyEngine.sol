// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IStrategyEngine
 * @notice 策略引擎接口
 */
interface IStrategyEngine {
    // ============ 枚举 ============

    /// @notice 策略类型
    enum StrategyType {
        LIMIT_ORDER,    // 限价单：当价格到达目标价时执行
        DCA,            // 定投：按固定时间间隔买入固定金额
        TAKE_PROFIT,    // 止盈：价格上涨到目标时卖出
        STOP_LOSS       // 止损：价格下跌到目标时卖出
    }

    // ============ 结构体 ============

    /// @notice 策略结构体
    struct Strategy {
        StrategyType strategyType;      // 策略类型
        address agentAccountAddress;    // 执行交易的 AgentAccount
        uint256 agentTokenId;           // Agent tokenId
        address tokenIn;                // 输入 token
        address tokenOut;               // 输出 token
        uint256 amountIn;               // 每次交易金额
        uint256 targetPrice;            // 目标价格（6位精度）
        uint256 interval;               // DCA 间隔秒数
        uint256 lastExecuted;           // 上次执行时间
        uint256 maxExecutions;          // 最大执行次数（0=无限）
        uint256 executionCount;         // 已执行次数
        uint256 slippageBps;            // 滑点容忍度（基点，50 = 0.5%）
        bool isActive;                  // 是否激活
        address creator;                // 策略创建者
    }

    // ============ 事件 ============

    /// @notice 策略创建事件
    event StrategyCreated(
        uint256 indexed strategyId,
        address indexed creator,
        StrategyType strategyType,
        address agentAccountAddress
    );

    /// @notice 策略取消事件
    event StrategyCancelled(uint256 indexed strategyId);

    /// @notice 策略执行事件
    event StrategyExecuted(
        uint256 indexed strategyId,
        uint256 amountIn,
        uint256 amountOut,
        uint256 executionCount
    );

    // ============ 函数 ============

    /// @notice 创建策略
    /// @param slippageBps 滑点容忍度（基点，50 = 0.5%，默认建议 50-100）
    function createStrategy(
        StrategyType strategyType,
        address agentAccountAddress,
        uint256 agentTokenId,
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        uint256 targetPrice,
        uint256 interval,
        uint256 maxExecutions,
        uint256 slippageBps
    ) external returns (uint256 strategyId);

    /// @notice 取消策略
    function cancelStrategy(uint256 strategyId) external;

    /// @notice 执行策略（Keeper 调用）
    function executeStrategy(uint256 strategyId) external;

    /// @notice 检查策略是否可执行（给 Keeper 用）
    function checkUpkeep(uint256 strategyId) external view returns (bool canExecute, bytes memory reason);

    /// @notice 执行策略（Chainlink Automation 接口）
    function performUpkeep(bytes calldata performData) external;

    /// @notice 获取策略信息
    function getStrategy(uint256 strategyId) external view returns (Strategy memory);

    /// @notice 获取用户的所有策略 ID
    function getUserStrategies(address user) external view returns (uint256[] memory);

    /// @notice 获取 Agent 的所有策略 ID
    function getAgentStrategies(uint256 agentTokenId) external view returns (uint256[] memory);
}
