// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "../../src/interfaces/external/ISwapRouter02.sol";

/**
 * @title MockSwapRouter
 * @notice 测试用 Uniswap V3 SwapRouter
 */
contract MockSwapRouter is ISwapRouter02 {
    using SafeERC20 for IERC20;

    // 模拟交换比率（1:1）
    uint256 public exchangeRate = 1e18;

    function setExchangeRate(uint256 rate) external {
        exchangeRate = rate;
    }

    function exactInputSingle(ExactInputSingleParams calldata params)
        external
        payable
        override
        returns (uint256 amountOut)
    {
        // 从调用者转入 tokenIn
        IERC20(params.tokenIn).safeTransferFrom(msg.sender, address(this), params.amountIn);

        // 计算输出金额
        amountOut = (params.amountIn * exchangeRate) / 1e18;

        // 检查最小输出
        require(amountOut >= params.amountOutMinimum, "Too little received");

        // 转出 tokenOut
        IERC20(params.tokenOut).safeTransfer(params.recipient, amountOut);
    }

    function exactInput(ExactInputParams calldata params)
        external
        payable
        override
        returns (uint256 amountOut)
    {
        // 简化实现：直接使用 amountIn
        amountOut = (params.amountIn * exchangeRate) / 1e18;
        require(amountOut >= params.amountOutMinimum, "Too little received");
    }

    function exactOutputSingle(ExactOutputSingleParams calldata params)
        external
        payable
        override
        returns (uint256 amountIn)
    {
        amountIn = (params.amountOut * 1e18) / exchangeRate;
        require(amountIn <= params.amountInMaximum, "Too much requested");
    }

    function exactOutput(ExactOutputParams calldata params)
        external
        payable
        override
        returns (uint256 amountIn)
    {
        amountIn = (params.amountOut * 1e18) / exchangeRate;
        require(amountIn <= params.amountInMaximum, "Too much requested");
    }

    // 用于测试：给合约铸造 token
    function mintToken(address token, uint256 amount) external {
        // 假设 MockERC20 有 mint 函数
        (bool success,) = token.call(abi.encodeWithSignature("mint(address,uint256)", address(this), amount));
        require(success, "Mint failed");
    }
}
