// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IAggregationRouterV5
 * @notice 1inch Aggregation Router V5 接口
 */
interface IAggregationRouterV5 {
    struct SwapDescription {
        address srcToken;
        address dstToken;
        address payable srcReceiver;
        address payable dstReceiver;
        uint256 amount;
        uint256 minReturnAmount;
        uint256 flags;
    }

    /// @notice 执行 swap 交易
    /// @param executor 执行器地址
    /// @param desc swap 描述
    /// @param permit permit 数据
    /// @param data 执行数据
    /// @return returnAmount 返回金额
    /// @return spentAmount 花费金额
    function swap(
        address executor,
        SwapDescription calldata desc,
        bytes calldata permit,
        bytes calldata data
    ) external payable returns (uint256 returnAmount, uint256 spentAmount);

    /// @notice 使用 Uniswap V3 执行 swap
    function uniswapV3Swap(
        uint256 amount,
        uint256 minReturn,
        uint256[] calldata pools
    ) external payable returns (uint256 returnAmount);

    /// @notice 使用给定数据执行 swap
    function clipperSwap(
        address clipperExchange,
        address srcToken,
        address dstToken,
        uint256 inputAmount,
        uint256 outputAmount,
        uint256 goodUntil,
        bytes32 r,
        bytes32 vs
    ) external payable returns (uint256 returnAmount);
}
