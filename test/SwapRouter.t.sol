// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/AgentRegistry.sol";
import "../src/AgentAccount.sol";
import "../src/AgentAccountFactory.sol";
import "../src/AgentRank.sol";
import "../src/SwapRouter.sol";
import "./mocks/MockERC20.sol";
import "./mocks/MockPriceFeed.sol";
import "./mocks/MockSwapRouter.sol";
import "./mocks/MockAggregationRouter.sol";

/**
 * @title SwapRouterTest
 * @notice SwapRouter 合约测试
 */
contract SwapRouterTest is Test {
    // 合约实例
    AgentRegistry public registry;
    AgentAccountFactory public accountFactory;
    AgentRank public agentRank;
    SwapRouter public swapRouter;

    // Mock 合约
    MockERC20 public tokenIn;
    MockERC20 public tokenOut;
    MockPriceFeed public priceFeed;
    MockSwapRouter public mockUniswapRouter;
    MockAggregationRouter public mock1inchRouter;

    // 测试地址
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    address public agent = makeAddr("agent");
    address public feeCollector = makeAddr("feeCollector");
    address public strategyEngine = makeAddr("strategyEngine");

    // 测试数据
    uint256 public agentTokenId;
    address public accountAddress;

    // 事件定义
    event SwapExecuted(
        uint256 indexed agentTokenId,
        address indexed tokenIn,
        address indexed tokenOut,
        uint256 amountIn,
        uint256 amountOut,
        uint8 routerType,
        uint256 fee
    );
    event FeeCollected(address indexed token, uint256 amount);

    function setUp() public {
        // 部署 Mock 合约
        tokenIn = new MockERC20("Token In", "TIN", 18);
        tokenOut = new MockERC20("Token Out", "TOUT", 18);
        priceFeed = new MockPriceFeed(2000e8, 8);
        mockUniswapRouter = new MockSwapRouter();
        mock1inchRouter = new MockAggregationRouter();

        // 部署核心合约
        registry = new AgentRegistry();
        agentRank = new AgentRank();
        accountFactory = new AgentAccountFactory(address(registry), address(priceFeed));

        // 部署 SwapRouter
        swapRouter = new SwapRouter(
            address(registry),
            address(agentRank),
            address(mock1inchRouter),
            address(mockUniswapRouter),
            feeCollector
        );

        // 设置权限
        agentRank.grantRouterRole(address(swapRouter));
        swapRouter.setAuthorizedCaller(strategyEngine, true);

        // 注册 Agent 并创建账户
        vm.prank(alice);
        agentTokenId = registry.registerAgent("ipfs://test");

        // 创建账户时直接授权 StrategyEngine
        address[] memory emptyTokens = new address[](0);
        address[] memory additionalAgents = new address[](1);
        additionalAgents[0] = strategyEngine;
        vm.prank(alice);
        accountAddress = accountFactory.createAccount(
            alice,
            agent,
            agentTokenId,
            0,  // perTxLimit
            0,  // dailyLimit
            emptyTokens,
            additionalAgents
        );

        // 给账户和 Mock Router 铸造 tokens
        tokenIn.mint(accountAddress, 10000e18);
        tokenOut.mint(address(mockUniswapRouter), 100000e18);
        tokenOut.mint(address(mock1inchRouter), 100000e18);

        // 授权 SwapRouter 从 AgentAccount 转移 token
        vm.prank(alice);
        AgentAccount(payable(accountAddress)).execute(
            address(tokenIn),
            0,
            abi.encodeWithSelector(IERC20.approve.selector, address(swapRouter), type(uint256).max)
        );
    }

    // ============ Uniswap V3 Swap 测试 ============

    function test_SwapViaUniswapV3() public {
        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2, // 强制使用 Uniswap V3
            feeTier: 0,    // 默认费率
            routerData: ""
        });

        uint256 tokenInBefore = tokenIn.balanceOf(accountAddress);
        uint256 tokenOutBefore = tokenOut.balanceOf(accountAddress);

        vm.prank(strategyEngine);
        uint256 amountOut = swapRouter.swap(params);

        uint256 tokenInAfter = tokenIn.balanceOf(accountAddress);
        uint256 tokenOutAfter = tokenOut.balanceOf(accountAddress);

        // 验证 tokenIn 减少
        assertEq(tokenInBefore - tokenInAfter, 100e18);

        // 验证 tokenOut 增加（扣除手续费后）
        assertGt(tokenOutAfter - tokenOutBefore, 0);

        // 验证返回值
        assertGt(amountOut, 0);
    }

    function test_SwapVia1inch() public {
        // 构造 1inch swap 的 calldata
        bytes memory oneInchData = abi.encodeWithSelector(
            MockAggregationRouter.executeSwap.selector,
            address(tokenIn),
            address(tokenOut),
            100e18,
            address(swapRouter)
        );

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 1, // 强制使用 1inch
            feeTier: 0,
            routerData: oneInchData
        });

        uint256 tokenInBefore = tokenIn.balanceOf(accountAddress);

        vm.prank(strategyEngine);
        uint256 amountOut = swapRouter.swap(params);

        uint256 tokenInAfter = tokenIn.balanceOf(accountAddress);

        assertEq(tokenInBefore - tokenInAfter, 100e18);
        assertGt(amountOut, 0);
    }

    // ============ 自动路由选择测试 ============

    function test_AutoRouter_WithoutData_UsesUniswap() public {
        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 0, // 自动选择
            feeTier: 0,
            routerData: "" // 没有 1inch 数据，应该用 Uniswap
        });

        vm.prank(strategyEngine);
        uint256 amountOut = swapRouter.swap(params);

        assertGt(amountOut, 0);
    }

    function test_AutoRouter_WithData_Uses1inch() public {
        bytes memory oneInchData = abi.encodeWithSelector(
            MockAggregationRouter.executeSwap.selector,
            address(tokenIn),
            address(tokenOut),
            100e18,
            address(swapRouter)
        );

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 0, // 自动选择
            feeTier: 0,
            routerData: oneInchData // 有 1inch 数据，应该用 1inch
        });

        vm.prank(strategyEngine);
        uint256 amountOut = swapRouter.swap(params);

        assertGt(amountOut, 0);
    }

    // ============ 手续费计算测试 ============

    function test_FeeCalculation() public {
        // 设置交换比率为 1:1，方便计算
        mockUniswapRouter.setExchangeRate(1e18);

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 1000e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        uint256 feeCollectorBefore = tokenOut.balanceOf(feeCollector);

        vm.prank(strategyEngine);
        uint256 amountOut = swapRouter.swap(params);

        uint256 feeCollectorAfter = tokenOut.balanceOf(feeCollector);

        // 手续费 = 1000 * 0.1% = 1
        uint256 fee = feeCollectorAfter - feeCollectorBefore;
        assertEq(fee, 1e18); // 1 token 手续费

        // 用户收到 = 1000 - 1 = 999
        assertEq(amountOut, 999e18);
    }

    function test_FeeRate() public view {
        // 默认手续费率 10 基点 = 0.1%
        assertEq(swapRouter.feeRate(), 10);
    }

    function test_SetFeeRate() public {
        swapRouter.setFeeRate(50); // 设置为 0.5%
        assertEq(swapRouter.feeRate(), 50);
    }

    function test_RevertWhen_FeeRateTooHigh() public {
        vm.expectRevert("Fee too high");
        swapRouter.setFeeRate(101); // 超过 1%
    }

    // ============ 滑点保护测试 ============

    function test_RevertWhen_InsufficientOutput() public {
        mockUniswapRouter.setExchangeRate(1e18); // 1:1

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 150e18, // 要求输出 150，但实际只有 99.9（扣除手续费）
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        vm.expectRevert(SwapRouter.InsufficientOutput.selector);
        swapRouter.swap(params);
    }

    function test_MinAmountOut_Passes() public {
        mockUniswapRouter.setExchangeRate(1e18);

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 99e18, // 扣除手续费后应该有 99.9
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        uint256 amountOut = swapRouter.swap(params);

        assertGe(amountOut, 99e18);
    }

    // ============ 权限检查测试 ============

    function test_RevertWhen_UnauthorizedAccount() public {
        // 创建一个没有授权 SwapRouter 的账户
        address unauthorizedAccount = makeAddr("unauthorizedAccount");
        tokenIn.mint(unauthorizedAccount, 1000e18);
        // 注意：没有授权 SwapRouter

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: unauthorizedAccount,
            agentTokenId: 0,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        // 即使是授权的 caller，但 agentAccount 没有授权 token，也会失败
        vm.prank(strategyEngine);
        vm.expectRevert(); // 会在 transferFrom 时失败（没有 allowance）
        swapRouter.swap(params);
    }

    function test_AuthorizedCallerCanSwap() public {
        // 授权 alice
        swapRouter.setAuthorizedCaller(alice, true);

        // alice 需要先授权 SwapRouter
        vm.prank(alice);
        tokenIn.approve(address(swapRouter), type(uint256).max);

        // 给 alice 一些 token
        tokenIn.mint(alice, 1000e18);

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: alice, // 使用 alice 作为账户
            agentTokenId: 0, // 无 agent
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(alice);
        uint256 amountOut = swapRouter.swap(params);

        assertGt(amountOut, 0);
    }

    // ============ Agent 验证测试 ============

    function test_RevertWhen_AgentNotRegistered() public {
        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: 999, // 不存在的 agent
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        vm.expectRevert(SwapRouter.AgentNotRegistered.selector);
        swapRouter.swap(params);
    }

    function test_SwapWithoutAgentId() public {
        // agentTokenId = 0 时不验证 agent
        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: 0, // 无 agent ID
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        uint256 amountOut = swapRouter.swap(params);

        assertGt(amountOut, 0);
    }

    // ============ AgentRank 记录测试 ============

    function test_RecordTrade_Called() public {
        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        swapRouter.swap(params);

        // 验证 AgentRank 记录了交易
        IAgentRank.ReputationData memory data = agentRank.getReputationData(agentTokenId);
        assertEq(data.totalTrades, 1);
        assertEq(data.successfulTrades, 1);
    }

    function test_RecordTrade_NotCalledWithoutAgentId() public {
        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: 0, // 无 agent ID
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        swapRouter.swap(params);

        // agentTokenId=0 时不记录
        IAgentRank.ReputationData memory data = agentRank.getReputationData(0);
        assertEq(data.totalTrades, 0);
    }

    // ============ Pausable 测试 ============

    function test_Pause() public {
        swapRouter.pause();
        assertTrue(swapRouter.paused());
    }

    function test_Unpause() public {
        swapRouter.pause();
        swapRouter.unpause();
        assertFalse(swapRouter.paused());
    }

    function test_RevertWhen_SwapWhilePaused() public {
        swapRouter.pause();

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        vm.expectRevert(); // EnforcedPause
        swapRouter.swap(params);
    }

    function test_SwapAfterUnpause() public {
        swapRouter.pause();
        swapRouter.unpause();

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        uint256 amountOut = swapRouter.swap(params);

        assertGt(amountOut, 0);
    }

    // ============ 管理函数测试 ============

    function test_SetAgentRegistry() public {
        address newRegistry = makeAddr("newRegistry");
        swapRouter.setAgentRegistry(newRegistry);
        assertEq(address(swapRouter.agentRegistry()), newRegistry);
    }

    function test_SetAgentRank() public {
        address newRank = makeAddr("newRank");
        swapRouter.setAgentRank(newRank);
        assertEq(address(swapRouter.agentRank()), newRank);
    }

    function test_SetOneInchRouter() public {
        address newRouter = makeAddr("newRouter");
        swapRouter.setOneInchRouter(newRouter);
        assertEq(swapRouter.oneInchRouter(), newRouter);
    }

    function test_SetUniswapV3Router() public {
        address newRouter = makeAddr("newRouter");
        swapRouter.setUniswapV3Router(newRouter);
        assertEq(swapRouter.uniswapV3Router(), newRouter);
    }

    function test_SetFeeCollector() public {
        address newCollector = makeAddr("newCollector");
        swapRouter.setFeeCollector(newCollector);
        assertEq(swapRouter.feeCollector(), newCollector);
    }

    function test_RevertWhen_SetZeroFeeCollector() public {
        vm.expectRevert(SwapRouter.ZeroAddress.selector);
        swapRouter.setFeeCollector(address(0));
    }

    // ============ 紧急提取测试 ============

    function test_EmergencyWithdraw() public {
        // 给 SwapRouter 一些 token
        tokenIn.mint(address(swapRouter), 1000e18);

        uint256 ownerBefore = tokenIn.balanceOf(address(this));

        swapRouter.emergencyWithdraw(address(tokenIn), 500e18);

        uint256 ownerAfter = tokenIn.balanceOf(address(this));
        assertEq(ownerAfter - ownerBefore, 500e18);
    }

    function test_EmergencyWithdrawETH() public {
        // 给 SwapRouter 一些 ETH
        vm.deal(address(swapRouter), 1 ether);

        uint256 ownerBefore = address(this).balance;

        swapRouter.emergencyWithdrawETH();

        uint256 ownerAfter = address(this).balance;
        assertEq(ownerAfter - ownerBefore, 1 ether);
    }

    // ============ 事件测试 ============

    function test_EmitSwapExecuted() public {
        mockUniswapRouter.setExchangeRate(1e18);

        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        vm.expectEmit(true, true, true, false);
        emit SwapExecuted(
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0, // 不检查具体值
            2,
            0
        );

        swapRouter.swap(params);
    }

    // ============ 零地址检查测试 ============

    function test_RevertWhen_ZeroTokenIn() public {
        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(0), // 零地址
            tokenOut: address(tokenOut),
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        vm.expectRevert(SwapRouter.ZeroAddress.selector);
        swapRouter.swap(params);
    }

    function test_RevertWhen_ZeroTokenOut() public {
        ISwapRouter.SwapParams memory params = ISwapRouter.SwapParams({
            agentAccount: accountAddress,
            agentTokenId: agentTokenId,
            tokenIn: address(tokenIn),
            tokenOut: address(0), // 零地址
            amountIn: 100e18,
            minAmountOut: 0,
            routerType: 2,
            feeTier: 0,
            routerData: ""
        });

        vm.prank(strategyEngine);
        vm.expectRevert(SwapRouter.ZeroAddress.selector);
        swapRouter.swap(params);
    }

    // ============ 接收 ETH ============

    receive() external payable {}
}
