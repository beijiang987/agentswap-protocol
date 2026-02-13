// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title MockAggregationRouter
 * @notice 测试用 1inch Aggregation Router
 */
contract MockAggregationRouter {
    using SafeERC20 for IERC20;

    // 模拟交换比率（1:1 默认）
    uint256 public exchangeRate = 1e18;

    // 记录最后一次 swap 的参数
    address public lastSrcToken;
    address public lastDstToken;
    uint256 public lastAmount;
    address public lastCaller;

    function setExchangeRate(uint256 rate) external {
        exchangeRate = rate;
    }

    // 模拟 1inch swap 函数（通过 fallback 接收任意 calldata）
    fallback() external payable {
        // 解析 calldata（简化：假设前 4 字节是函数选择器，后面是参数）
        // 实际测试中我们会直接编码需要的数据
        lastCaller = msg.sender;
    }

    receive() external payable {}

    /**
     * @notice 模拟执行 swap
     * @dev 测试时先给本合约 mint tokenOut，然后调用此函数
     */
    function executeSwap(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        address recipient
    ) external returns (uint256 amountOut) {
        lastSrcToken = tokenIn;
        lastDstToken = tokenOut;
        lastAmount = amountIn;
        lastCaller = msg.sender;

        // 从调用者转入 tokenIn
        IERC20(tokenIn).safeTransferFrom(msg.sender, address(this), amountIn);

        // 计算输出
        amountOut = (amountIn * exchangeRate) / 1e18;

        // 转出 tokenOut
        IERC20(tokenOut).safeTransfer(recipient, amountOut);
    }
}
