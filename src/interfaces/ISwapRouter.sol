// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title ISwapRouter
 * @notice 聚合交易路由接口
 */
interface ISwapRouter {
    // ============ 结构体 ============

    /// @notice Swap 参数
    struct SwapParams {
        address agentAccount;       // 发起交易的 AgentAccount
        uint256 agentTokenId;       // Agent 身份 ID
        address tokenIn;            // 输入 token
        address tokenOut;           // 输出 token
        uint256 amountIn;           // 输入金额
        uint256 minAmountOut;       // 最小输出金额（防滑点）
        uint8 routerType;           // 路由类型：0=自动, 1=1inch, 2=UniswapV3
        uint24 feeTier;             // Uniswap V3 费率：500=0.05%, 3000=0.3%, 10000=1%（0=默认3000）
        bytes routerData;           // 路由数据（1inch calldata 或 Uniswap path）
    }

    // ============ 事件 ============

    /// @notice Swap 执行事件
    event SwapExecuted(
        uint256 indexed agentTokenId,
        address indexed tokenIn,
        address indexed tokenOut,
        uint256 amountIn,
        uint256 amountOut,
        uint8 routerType,
        uint256 fee
    );

    /// @notice 手续费收取事件
    event FeeCollected(address indexed token, uint256 amount);

    /// @notice Swap 失败事件
    event SwapFailed(
        uint256 indexed agentTokenId,
        address indexed tokenIn,
        address indexed tokenOut,
        uint256 amountIn,
        string reason
    );

    // ============ 函数 ============

    /// @notice 执行 swap
    /// @param params swap 参数
    /// @return amountOut 输出金额
    function swap(SwapParams calldata params) external returns (uint256 amountOut);

    /// @notice 执行 swap（带失败回退，用于记录失败交易到 AgentRank）
    /// @param params swap 参数
    /// @return success 是否成功
    /// @return amountOut 输出金额
    function swapWithFallback(SwapParams calldata params) external returns (bool success, uint256 amountOut);

    /// @notice 获取协议手续费率（基点，1 = 0.01%）
    function feeRate() external view returns (uint256);

    /// @notice 获取手续费收集地址
    function feeCollector() external view returns (address);

    /// @notice 暂停合约
    function pause() external;

    /// @notice 恢复合约
    function unpause() external;

    /// @notice 设置授权调用者（owner 或授权 Factory 可调用）
    /// @param caller 调用者地址
    /// @param authorized 是否授权
    function setAuthorizedCaller(address caller, bool authorized) external;
}
