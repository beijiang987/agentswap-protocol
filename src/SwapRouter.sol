// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "./interfaces/ISwapRouter.sol";
import "./interfaces/IAgentRegistry.sol";
import "./interfaces/IAgentRank.sol";
import "./interfaces/IAgentAccount.sol";
import "./interfaces/external/ISwapRouter02.sol";
import "./interfaces/external/IAggregationRouterV5.sol";

/**
 * @title SwapRouter
 * @notice 聚合交易路由合约
 * @dev 集成 1inch 和 Uniswap V3，自动选择最优路径
 */
contract SwapRouter is ISwapRouter, Ownable, ReentrancyGuard, Pausable {
    using SafeERC20 for IERC20;

    // ============ 常量 ============

    /// @notice 路由类型
    uint8 public constant ROUTER_AUTO = 0;
    uint8 public constant ROUTER_1INCH = 1;
    uint8 public constant ROUTER_UNISWAP_V3 = 2;

    /// @notice 默认手续费率（10 = 0.1%）
    uint256 public constant DEFAULT_FEE_RATE = 10;

    /// @notice 手续费精度（10000 = 100%）
    uint256 public constant FEE_PRECISION = 10000;

    // ============ 状态变量 ============

    /// @notice AgentRegistry 合约
    IAgentRegistry public agentRegistry;

    /// @notice AgentRank 合约
    IAgentRank public agentRank;

    /// @notice 1inch Router 地址
    address public oneInchRouter;

    /// @notice Uniswap V3 Router 地址
    address public uniswapV3Router;

    /// @notice 手续费率（基点）
    uint256 public override feeRate;

    /// @notice 手续费收集地址
    address public override feeCollector;

    /// @notice 授权的调用者（AgentAccount 或 StrategyEngine）
    mapping(address => bool) public authorizedCallers;

    /// @notice 授权的工厂合约（可以调用 setAuthorizedCaller）
    mapping(address => bool) public authorizedFactories;

    // ============ 错误定义 ============

    error ZeroAddress();
    error InvalidRouterType();
    error InvalidMinAmountOut();
    error InsufficientOutput();
    error AgentNotRegistered();
    error NotAuthorized();
    error SwapExecutionError();
    error TransferFailed();
    error UnexpectedTokenInDecrease();

    // ============ 修饰符 ============

    modifier onlyAuthorized() {
        // 允许 AgentAccount、StrategyEngine 或 owner 调用
        if (!authorizedCallers[msg.sender] && msg.sender != owner()) {
            revert NotAuthorized();
        }
        _;
    }

    modifier onlyOwnerOrFactory() {
        // 允许 owner 或授权的 Factory 调用
        if (msg.sender != owner() && !authorizedFactories[msg.sender]) {
            revert NotAuthorized();
        }
        _;
    }

    // ============ 构造函数 ============

    constructor(
        address _agentRegistry,
        address _agentRank,
        address _oneInchRouter,
        address _uniswapV3Router,
        address _feeCollector
    ) Ownable(msg.sender) {
        if (_feeCollector == address(0)) revert ZeroAddress();

        agentRegistry = IAgentRegistry(_agentRegistry);
        agentRank = IAgentRank(_agentRank);
        oneInchRouter = _oneInchRouter;
        uniswapV3Router = _uniswapV3Router;
        feeCollector = _feeCollector;
        feeRate = DEFAULT_FEE_RATE;
    }

    // ============ Swap 函数 ============

    /**
     * @notice 执行 swap
     * @param params swap 参数
     * @return amountOut 输出金额
     * @dev 调用者必须是授权的调用者（StrategyEngine 或其他授权地址）
     *      调用前必须确保 AgentAccount 已经 approve 给 SwapRouter 足够的 tokenIn
     */
    function swap(SwapParams calldata params)
        external
        override
        nonReentrant
        whenNotPaused
        onlyAuthorized
        returns (uint256 amountOut)
    {
        // 验证参数
        if (params.tokenIn == address(0) || params.tokenOut == address(0)) {
            revert ZeroAddress();
        }

        // 验证 Agent（如果提供了 tokenId）
        if (params.agentTokenId > 0) {
            if (address(agentRegistry) != address(0)) {
                if (!agentRegistry.isRegisteredAgent(params.agentTokenId)) {
                    revert AgentNotRegistered();
                }
            }
        }

        // 从 AgentAccount 转入 token
        IERC20(params.tokenIn).safeTransferFrom(
            params.agentAccount,
            address(this),
            params.amountIn
        );

        // 根据路由类型执行 swap
        if (params.routerType == ROUTER_AUTO) {
            // 自动选择：如果有 1inch 数据就用 1inch，否则用 Uniswap V3
            if (params.routerData.length > 0 && oneInchRouter != address(0)) {
                amountOut = _swapVia1inch(params);
            } else if (uniswapV3Router != address(0)) {
                amountOut = _swapViaUniswapV3(params);
            } else {
                revert InvalidRouterType();
            }
        } else if (params.routerType == ROUTER_1INCH) {
            amountOut = _swapVia1inch(params);
        } else if (params.routerType == ROUTER_UNISWAP_V3) {
            amountOut = _swapViaUniswapV3(params);
        } else {
            revert InvalidRouterType();
        }

        // 扣除手续费
        uint256 fee = (amountOut * feeRate) / FEE_PRECISION;
        uint256 amountOutAfterFee = amountOut - fee;

        // 验证最小输出
        if (params.minAmountOut > 0 && amountOutAfterFee < params.minAmountOut) {
            revert InsufficientOutput();
        }

        // 转出 token 到 AgentAccount
        IERC20(params.tokenOut).safeTransfer(params.agentAccount, amountOutAfterFee);

        // 收取手续费
        if (fee > 0) {
            IERC20(params.tokenOut).safeTransfer(feeCollector, fee);
            emit FeeCollected(params.tokenOut, fee);
        }

        // 记录交易结果到 AgentRank
        if (address(agentRank) != address(0) && params.agentTokenId > 0) {
            // 交易成功
            agentRank.recordTrade(params.agentTokenId, msg.sender, true);
        }

        emit SwapExecuted(
            params.agentTokenId,
            params.tokenIn,
            params.tokenOut,
            params.amountIn,
            amountOutAfterFee,
            params.routerType,
            fee
        );

        return amountOutAfterFee;
    }

    /**
     * @notice 执行 swap（带失败回退）
     * @param params swap 参数
     * @return success 是否成功
     * @return amountOut 输出金额
     * @dev 失败时会记录到 AgentRank 并 emit SwapFailed 事件，而不是 revert
     *      调用者必须是授权的调用者（StrategyEngine 或其他授权地址）
     *      调用前必须确保 AgentAccount 已经 approve 给 SwapRouter 足够的 tokenIn
     */
    function swapWithFallback(SwapParams calldata params)
        external
        override
        nonReentrant
        whenNotPaused
        onlyAuthorized
        returns (bool success, uint256 amountOut)
    {
        try this.swapInternal(params) returns (uint256 result) {
            return (true, result);
        } catch Error(string memory reason) {
            // 记录失败交易到 AgentRank
            if (address(agentRank) != address(0) && params.agentTokenId > 0) {
                agentRank.recordTrade(params.agentTokenId, msg.sender, false);
            }

            emit SwapFailed(
                params.agentTokenId,
                params.tokenIn,
                params.tokenOut,
                params.amountIn,
                reason
            );

            return (false, 0);
        } catch {
            // 记录失败交易到 AgentRank
            if (address(agentRank) != address(0) && params.agentTokenId > 0) {
                agentRank.recordTrade(params.agentTokenId, msg.sender, false);
            }

            emit SwapFailed(
                params.agentTokenId,
                params.tokenIn,
                params.tokenOut,
                params.amountIn,
                "Unknown error"
            );

            return (false, 0);
        }
    }

    /**
     * @notice 内部 swap 函数（供 swapWithFallback 用 try/catch 调用）
     * @dev 这是一个 external 函数，因为 try/catch 只能用于 external 调用
     */
    function swapInternal(SwapParams calldata params)
        external
        returns (uint256 amountOut)
    {
        // 只能被自己调用
        require(msg.sender == address(this), "Only self");

        // 验证参数
        if (params.tokenIn == address(0) || params.tokenOut == address(0)) {
            revert ZeroAddress();
        }

        // 验证 Agent（如果提供了 tokenId）
        if (params.agentTokenId > 0) {
            if (address(agentRegistry) != address(0)) {
                if (!agentRegistry.isRegisteredAgent(params.agentTokenId)) {
                    revert AgentNotRegistered();
                }
            }
        }

        // 从 AgentAccount 转入 token
        IERC20(params.tokenIn).safeTransferFrom(
            params.agentAccount,
            address(this),
            params.amountIn
        );

        // 根据路由类型执行 swap
        if (params.routerType == ROUTER_AUTO) {
            if (params.routerData.length > 0 && oneInchRouter != address(0)) {
                amountOut = _swapVia1inch(params);
            } else if (uniswapV3Router != address(0)) {
                amountOut = _swapViaUniswapV3(params);
            } else {
                revert InvalidRouterType();
            }
        } else if (params.routerType == ROUTER_1INCH) {
            amountOut = _swapVia1inch(params);
        } else if (params.routerType == ROUTER_UNISWAP_V3) {
            amountOut = _swapViaUniswapV3(params);
        } else {
            revert InvalidRouterType();
        }

        // 扣除手续费
        uint256 fee = (amountOut * feeRate) / FEE_PRECISION;
        uint256 amountOutAfterFee = amountOut - fee;

        // 验证最小输出
        if (params.minAmountOut > 0 && amountOutAfterFee < params.minAmountOut) {
            revert InsufficientOutput();
        }

        // 转出 token 到 AgentAccount
        IERC20(params.tokenOut).safeTransfer(params.agentAccount, amountOutAfterFee);

        // 收取手续费
        if (fee > 0) {
            IERC20(params.tokenOut).safeTransfer(feeCollector, fee);
            emit FeeCollected(params.tokenOut, fee);
        }

        // 记录交易结果到 AgentRank
        if (address(agentRank) != address(0) && params.agentTokenId > 0) {
            agentRank.recordTrade(params.agentTokenId, msg.sender, true);
        }

        emit SwapExecuted(
            params.agentTokenId,
            params.tokenIn,
            params.tokenOut,
            params.amountIn,
            amountOutAfterFee,
            params.routerType,
            fee
        );

        return amountOutAfterFee;
    }

    // ============ 内部函数 ============

    /**
     * @notice 通过 1inch 执行 swap
     * @dev 验证 tokenIn 减少量不超过 amountIn，防止恶意 calldata
     */
    function _swapVia1inch(SwapParams calldata params) internal returns (uint256 amountOut) {
        if (oneInchRouter == address(0)) revert ZeroAddress();

        // 记录 tokenIn 余额
        uint256 tokenInBalanceBefore = IERC20(params.tokenIn).balanceOf(address(this));

        // 授权 1inch Router
        IERC20(params.tokenIn).forceApprove(oneInchRouter, params.amountIn);

        // 记录 tokenOut 余额
        uint256 tokenOutBalanceBefore = IERC20(params.tokenOut).balanceOf(address(this));

        // 调用 1inch Router
        (bool success,) = oneInchRouter.call(params.routerData);
        if (!success) revert SwapExecutionError();

        // 验证 tokenIn 减少量不超过 amountIn
        uint256 tokenInBalanceAfter = IERC20(params.tokenIn).balanceOf(address(this));
        uint256 tokenInUsed = tokenInBalanceBefore - tokenInBalanceAfter;
        if (tokenInUsed > params.amountIn) revert UnexpectedTokenInDecrease();

        // 计算实际输出
        uint256 tokenOutBalanceAfter = IERC20(params.tokenOut).balanceOf(address(this));
        amountOut = tokenOutBalanceAfter - tokenOutBalanceBefore;

        // 清除授权
        IERC20(params.tokenIn).forceApprove(oneInchRouter, 0);
    }

    /**
     * @notice 通过 Uniswap V3 执行 swap
     * @dev 支持自定义 feeTier：500=0.05%, 3000=0.3%, 10000=1%
     */
    function _swapViaUniswapV3(SwapParams calldata params) internal returns (uint256 amountOut) {
        if (uniswapV3Router == address(0)) revert ZeroAddress();

        // 授权 Uniswap V3 Router
        IERC20(params.tokenIn).forceApprove(uniswapV3Router, params.amountIn);

        ISwapRouter02 router = ISwapRouter02(uniswapV3Router);

        // 如果有 path 数据，使用多跳
        if (params.routerData.length > 0) {
            ISwapRouter02.ExactInputParams memory exactParams = ISwapRouter02.ExactInputParams({
                path: params.routerData,
                recipient: address(this),
                amountIn: params.amountIn,
                amountOutMinimum: 0 // 我们自己做检查
            });

            amountOut = router.exactInput(exactParams);
        } else {
            // 单跳，使用指定费率或默认 3000 (0.3%)
            uint24 fee = params.feeTier > 0 ? params.feeTier : 3000;

            ISwapRouter02.ExactInputSingleParams memory singleParams = ISwapRouter02.ExactInputSingleParams({
                tokenIn: params.tokenIn,
                tokenOut: params.tokenOut,
                fee: fee,
                recipient: address(this),
                amountIn: params.amountIn,
                amountOutMinimum: 0, // 我们自己做检查
                sqrtPriceLimitX96: 0
            });

            amountOut = router.exactInputSingle(singleParams);
        }

        // 清除授权
        IERC20(params.tokenIn).forceApprove(uniswapV3Router, 0);
    }

    // ============ 管理函数 ============

    /**
     * @notice 设置 AgentRegistry
     */
    function setAgentRegistry(address _registry) external onlyOwner {
        agentRegistry = IAgentRegistry(_registry);
    }

    /**
     * @notice 设置 AgentRank
     */
    function setAgentRank(address _rank) external onlyOwner {
        agentRank = IAgentRank(_rank);
    }

    /**
     * @notice 设置 1inch Router
     */
    function setOneInchRouter(address _router) external onlyOwner {
        oneInchRouter = _router;
    }

    /**
     * @notice 设置 Uniswap V3 Router
     */
    function setUniswapV3Router(address _router) external onlyOwner {
        uniswapV3Router = _router;
    }

    /**
     * @notice 设置手续费率
     * @param _feeRate 手续费率（基点，最大 100 = 1%）
     */
    function setFeeRate(uint256 _feeRate) external onlyOwner {
        require(_feeRate <= 100, "Fee too high"); // 最大 1%
        feeRate = _feeRate;
    }

    /**
     * @notice 设置手续费收集地址
     */
    function setFeeCollector(address _collector) external onlyOwner {
        if (_collector == address(0)) revert ZeroAddress();
        feeCollector = _collector;
    }

    /**
     * @notice 设置授权调用者
     * @dev owner 或授权的 Factory 可调用
     */
    function setAuthorizedCaller(address caller, bool authorized) external onlyOwnerOrFactory {
        authorizedCallers[caller] = authorized;
    }

    /**
     * @notice 设置授权工厂（仅 owner 可调用）
     * @param factory 工厂合约地址
     * @param authorized 是否授权
     */
    function setAuthorizedFactory(address factory, bool authorized) external onlyOwner {
        authorizedFactories[factory] = authorized;
    }

    /**
     * @notice 暂停合约
     */
    function pause() external override onlyOwner {
        _pause();
    }

    /**
     * @notice 恢复合约
     */
    function unpause() external override onlyOwner {
        _unpause();
    }

    /**
     * @notice 紧急提取 token（仅 owner）
     */
    function emergencyWithdraw(address token, uint256 amount) external onlyOwner {
        IERC20(token).safeTransfer(owner(), amount);
    }

    /**
     * @notice 紧急提取 ETH（仅 owner）
     */
    function emergencyWithdrawETH() external onlyOwner {
        (bool success,) = owner().call{value: address(this).balance}("");
        if (!success) revert TransferFailed();
    }

    // ============ 接收 ETH ============

    receive() external payable {}
}
