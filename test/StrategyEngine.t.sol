// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/AgentRegistry.sol";
import "../src/AgentAccount.sol";
import "../src/AgentAccountFactory.sol";
import "../src/AgentRank.sol";
import "../src/StrategyEngine.sol";
import "../src/SwapRouter.sol";
import "./mocks/MockERC20.sol";
import "./mocks/MockPriceFeed.sol";
import "./mocks/MockSwapRouter.sol";

/**
 * @title StrategyEngineTest
 * @notice StrategyEngine 合约测试
 */
contract StrategyEngineTest is Test {
    // 合约实例
    AgentRegistry public registry;
    AgentAccountFactory public accountFactory;
    AgentRank public agentRank;
    StrategyEngine public strategyEngine;
    SwapRouter public swapRouter;

    // Mock 合约
    MockERC20 public tokenIn;
    MockERC20 public tokenOut;
    MockPriceFeed public priceFeed;
    MockSwapRouter public mockUniswapRouter;

    // 测试地址
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    address public agent = makeAddr("agent");
    address public keeper = makeAddr("keeper");
    address public feeCollector = makeAddr("feeCollector");

    // 测试数据
    uint256 public agentTokenId;
    address public accountAddress;

    // 事件定义
    event StrategyCreated(
        uint256 indexed strategyId,
        address indexed creator,
        IStrategyEngine.StrategyType strategyType,
        address agentAccountAddress
    );
    event StrategyCancelled(uint256 indexed strategyId);
    event StrategyExecuted(
        uint256 indexed strategyId,
        uint256 amountIn,
        uint256 amountOut,
        uint256 executionCount
    );

    function setUp() public {
        // 设置合理的时间戳（2024年1月1日）
        vm.warp(1704067200);

        // 部署 Mock 合约
        tokenIn = new MockERC20("Token In", "TIN", 18);
        tokenOut = new MockERC20("Token Out", "TOUT", 18);
        priceFeed = new MockPriceFeed(1000000, 6); // 价格 1.0（6位精度）
        mockUniswapRouter = new MockSwapRouter();

        // 部署核心合约
        registry = new AgentRegistry();
        agentRank = new AgentRank();
        accountFactory = new AgentAccountFactory(address(registry), address(priceFeed));

        // 部署 SwapRouter
        swapRouter = new SwapRouter(
            address(registry),
            address(agentRank),
            address(0), // 无 1inch
            address(mockUniswapRouter),
            feeCollector
        );

        // 部署 StrategyEngine
        strategyEngine = new StrategyEngine();
        strategyEngine.setSwapRouter(address(swapRouter));
        strategyEngine.setKeeper(keeper, true);

        // 设置权限
        agentRank.grantRouterRole(address(swapRouter));
        swapRouter.setAuthorizedCaller(address(strategyEngine), true);

        // 注册 Agent 并创建账户
        vm.prank(alice);
        agentTokenId = registry.registerAgent("ipfs://test");

        // 创建账户时直接授权 StrategyEngine
        address[] memory emptyTokens = new address[](0);
        address[] memory additionalAgents = new address[](1);
        additionalAgents[0] = address(strategyEngine);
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

        // 给账户充值 tokenIn
        tokenIn.mint(accountAddress, 10000e18);

        // 给 MockSwapRouter 铸造 tokenOut（用于模拟输出）
        tokenOut.mint(address(mockUniswapRouter), 100000e18);

        // 设置 price feed
        strategyEngine.setPriceFeed(address(tokenIn), address(tokenOut), address(priceFeed));

        // 授权 SwapRouter 可以从 AgentAccount 转移 token
        vm.prank(alice);
        AgentAccount(payable(accountAddress)).execute(
            address(tokenIn),
            0,
            abi.encodeWithSelector(IERC20.approve.selector, address(swapRouter), type(uint256).max)
        );
    }

    // ============ 创建策略测试 ============

    function test_CreateLimitOrderStrategy() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.LIMIT_ORDER,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,     // amountIn
            900000,     // targetPrice（0.9，6位精度）
            0,          // interval（限价单不需要）
            1,          // maxExecutions
            50          // slippageBps (0.5%)
        );

        assertEq(strategyId, 1);

        IStrategyEngine.Strategy memory strategy = strategyEngine.getStrategy(strategyId);
        assertEq(uint8(strategy.strategyType), uint8(IStrategyEngine.StrategyType.LIMIT_ORDER));
        assertEq(strategy.agentAccountAddress, accountAddress);
        assertEq(strategy.amountIn, 100e18);
        assertEq(strategy.targetPrice, 900000);
        assertTrue(strategy.isActive);
    }

    function test_CreateDCAStrategy() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            50e18,      // amountIn
            0,          // targetPrice（DCA 不需要）
            1 days,     // interval
            30,         // maxExecutions（30次）
            50          // slippageBps
        );

        IStrategyEngine.Strategy memory strategy = strategyEngine.getStrategy(strategyId);
        assertEq(uint8(strategy.strategyType), uint8(IStrategyEngine.StrategyType.DCA));
        assertEq(strategy.interval, 1 days);
        assertEq(strategy.maxExecutions, 30);
    }

    function test_CreateTakeProfitStrategy() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.TAKE_PROFIT,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            200e18,
            1500000,    // 止盈价格 1.5
            0,
            1,
            50          // slippageBps
        );

        IStrategyEngine.Strategy memory strategy = strategyEngine.getStrategy(strategyId);
        assertEq(uint8(strategy.strategyType), uint8(IStrategyEngine.StrategyType.TAKE_PROFIT));
        assertEq(strategy.targetPrice, 1500000);
    }

    function test_CreateStopLossStrategy() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.STOP_LOSS,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            200e18,
            800000,     // 止损价格 0.8
            0,
            1,
            50          // slippageBps
        );

        IStrategyEngine.Strategy memory strategy = strategyEngine.getStrategy(strategyId);
        assertEq(uint8(strategy.strategyType), uint8(IStrategyEngine.StrategyType.STOP_LOSS));
        assertEq(strategy.targetPrice, 800000);
    }

    // ============ 边界条件测试 ============

    function test_RevertWhen_CreateWithZeroAmount() public {
        vm.prank(alice);
        vm.expectRevert(StrategyEngine.InvalidAmount.selector);
        strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.LIMIT_ORDER,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            0,          // amountIn = 0
            900000,
            0,
            1,
            50
        );
    }

    function test_RevertWhen_DCAWithZeroInterval() public {
        vm.prank(alice);
        vm.expectRevert(StrategyEngine.InvalidInterval.selector);
        strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            0,          // interval = 0 对于 DCA 是无效的
            10,
            50
        );
    }

    function test_RevertWhen_CreateWithZeroAddress() public {
        vm.prank(alice);
        vm.expectRevert(StrategyEngine.ZeroAddress.selector);
        strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.LIMIT_ORDER,
            address(0), // 零地址
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            900000,
            0,
            1,
            50
        );
    }

    // ============ 策略执行条件测试 ============

    function test_CheckUpkeep_LimitOrder_PriceNotReached() public {
        // 创建限价单：目标价格 0.9
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.LIMIT_ORDER,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            900000,     // 目标价格 0.9
            0,
            1,
            50
        );

        // 当前价格 1.0，高于目标价格，不应该执行
        (bool canExecute, bytes memory reason) = strategyEngine.checkUpkeep(strategyId);
        assertFalse(canExecute);
        assertEq(string(reason), "Price not reached");
    }

    function test_CheckUpkeep_LimitOrder_PriceReached() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.LIMIT_ORDER,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            900000,     // 目标价格 0.9
            0,
            1,
            50
        );

        // 设置价格为 0.85（低于目标价格）
        priceFeed.setPrice(850000);

        (bool canExecute,) = strategyEngine.checkUpkeep(strategyId);
        assertTrue(canExecute);
    }

    function test_CheckUpkeep_TakeProfit() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.TAKE_PROFIT,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            1200000,    // 止盈价格 1.2
            0,
            1,
            50
        );

        // 当前价格 1.0，低于止盈价格
        (bool canExecute, bytes memory reason) = strategyEngine.checkUpkeep(strategyId);
        assertFalse(canExecute);
        assertEq(string(reason), "Take profit not reached");

        // 设置价格为 1.3（高于止盈价格）
        priceFeed.setPrice(1300000);

        (canExecute,) = strategyEngine.checkUpkeep(strategyId);
        assertTrue(canExecute);
    }

    function test_CheckUpkeep_StopLoss() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.STOP_LOSS,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            800000,     // 止损价格 0.8
            0,
            1,
            50
        );

        // 当前价格 1.0，高于止损价格
        (bool canExecute, bytes memory reason) = strategyEngine.checkUpkeep(strategyId);
        assertFalse(canExecute);
        assertEq(string(reason), "Stop loss not reached");

        // 设置价格为 0.75（低于止损价格）
        priceFeed.setPrice(750000);

        (canExecute,) = strategyEngine.checkUpkeep(strategyId);
        assertTrue(canExecute);
    }

    // ============ DCA 间隔测试 ============

    function test_CheckUpkeep_DCA_IntervalNotReached() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            1 hours,    // 1小时间隔
            10,
            50
        );

        // 首次可以执行
        (bool canExecute,) = strategyEngine.checkUpkeep(strategyId);
        assertTrue(canExecute);

        // 执行策略
        vm.prank(keeper);
        strategyEngine.executeStrategy(strategyId);

        // 立即检查，间隔未到
        (canExecute,) = strategyEngine.checkUpkeep(strategyId);
        assertFalse(canExecute);

        // 前进 30 分钟，仍然不能执行
        vm.warp(block.timestamp + 30 minutes);
        (canExecute,) = strategyEngine.checkUpkeep(strategyId);
        assertFalse(canExecute);

        // 前进到 1 小时后，可以执行
        vm.warp(block.timestamp + 31 minutes);
        (canExecute,) = strategyEngine.checkUpkeep(strategyId);
        assertTrue(canExecute);
    }

    // ============ 最大执行次数测试 ============

    function test_MaxExecutions() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            10e18,
            0,
            1 hours,
            3,          // 最大执行 3 次
            50
        );

        // 执行 3 次
        for (uint256 i = 0; i < 3; i++) {
            vm.prank(keeper);
            strategyEngine.executeStrategy(strategyId);
            vm.warp(block.timestamp + 2 hours);
            // 更新价格喂价时间戳，避免 StalePrice 错误
            priceFeed.setUpdatedAt(block.timestamp);
        }

        // 策略应该自动停用
        IStrategyEngine.Strategy memory strategy = strategyEngine.getStrategy(strategyId);
        assertFalse(strategy.isActive);
        assertEq(strategy.executionCount, 3);

        // 无法再执行
        (bool canExecute, bytes memory reason) = strategyEngine.checkUpkeep(strategyId);
        assertFalse(canExecute);
        assertEq(string(reason), "Strategy not active");
    }

    // ============ 取消策略测试 ============

    function test_CancelStrategy() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            1 hours,
            10,
            50
        );

        // 创建者取消
        vm.prank(alice);
        strategyEngine.cancelStrategy(strategyId);

        IStrategyEngine.Strategy memory strategy = strategyEngine.getStrategy(strategyId);
        assertFalse(strategy.isActive);
    }

    function test_RevertWhen_CancelNotCreator() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            1 hours,
            10,
            50
        );

        // Bob 不是创建者，无法取消
        vm.prank(bob);
        vm.expectRevert(StrategyEngine.NotStrategyCreator.selector);
        strategyEngine.cancelStrategy(strategyId);
    }

    function test_RevertWhen_ExecuteCancelledStrategy() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            1 hours,
            10,
            50
        );

        // 取消策略
        vm.prank(alice);
        strategyEngine.cancelStrategy(strategyId);

        // 尝试执行已取消的策略
        vm.prank(keeper);
        vm.expectRevert(StrategyEngine.StrategyNotActive.selector);
        strategyEngine.executeStrategy(strategyId);
    }

    // ============ Keeper 权限测试 ============

    function test_RevertWhen_ExecuteNotKeeper() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            1 hours,
            10,
            50
        );

        // Bob 不是 keeper
        vm.prank(bob);
        vm.expectRevert(StrategyEngine.NotKeeper.selector);
        strategyEngine.executeStrategy(strategyId);
    }

    // ============ 策略执行测试 ============

    function test_ExecuteStrategy_DCA() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            1 hours,
            5,
            50
        );

        uint256 tokenInBefore = tokenIn.balanceOf(accountAddress);

        // Keeper 执行策略
        vm.prank(keeper);
        strategyEngine.executeStrategy(strategyId);

        // 验证 tokenIn 减少
        uint256 tokenInAfter = tokenIn.balanceOf(accountAddress);
        assertLt(tokenInAfter, tokenInBefore);

        // 验证执行次数
        IStrategyEngine.Strategy memory strategy = strategyEngine.getStrategy(strategyId);
        assertEq(strategy.executionCount, 1);
        assertGt(strategy.lastExecuted, 0);
    }

    // ============ 余额不足测试 ============

    function test_CheckUpkeep_InsufficientBalance() public {
        // 创建一个需要大量 token 的策略
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100000e18,  // 需要 100000 tokens，账户只有 10000
            0,
            1 hours,
            1,
            50
        );

        (bool canExecute, bytes memory reason) = strategyEngine.checkUpkeep(strategyId);
        assertFalse(canExecute);
        assertEq(string(reason), "Insufficient balance");
    }

    // ============ 查询函数测试 ============

    function test_GetUserStrategies() public {
        vm.startPrank(alice);

        strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            1 hours,
            10,
            50
        );

        strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.LIMIT_ORDER,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            50e18,
            900000,
            0,
            1,
            50
        );

        vm.stopPrank();

        uint256[] memory strategies = strategyEngine.getUserStrategies(alice);
        assertEq(strategies.length, 2);
        assertEq(strategies[0], 1);
        assertEq(strategies[1], 2);
    }

    function test_GetAgentStrategies() public {
        vm.prank(alice);
        strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            1 hours,
            10,
            50
        );

        uint256[] memory strategies = strategyEngine.getAgentStrategies(agentTokenId);
        assertEq(strategies.length, 1);
        assertEq(strategies[0], 1);
    }

    // ============ performUpkeep 测试 ============

    function test_PerformUpkeep() public {
        vm.prank(alice);
        uint256 strategyId = strategyEngine.createStrategy(
            IStrategyEngine.StrategyType.DCA,
            accountAddress,
            agentTokenId,
            address(tokenIn),
            address(tokenOut),
            100e18,
            0,
            1 hours,
            5,
            50
        );

        // 使用 performUpkeep 接口执行
        bytes memory performData = abi.encode(strategyId);

        vm.prank(keeper);
        strategyEngine.performUpkeep(performData);

        IStrategyEngine.Strategy memory strategy = strategyEngine.getStrategy(strategyId);
        assertEq(strategy.executionCount, 1);
    }

    // ============ 管理函数测试 ============

    function test_SetSwapRouter() public {
        address newRouter = makeAddr("newRouter");
        strategyEngine.setSwapRouter(newRouter);
        assertEq(address(strategyEngine.swapRouter()), newRouter);
    }

    function test_SetKeeper() public {
        address newKeeper = makeAddr("newKeeper");
        strategyEngine.setKeeper(newKeeper, true);
        assertTrue(strategyEngine.keepers(newKeeper));

        strategyEngine.setKeeper(newKeeper, false);
        assertFalse(strategyEngine.keepers(newKeeper));
    }

    // ============ 不存在的策略测试 ============

    function test_RevertWhen_GetNonExistentStrategy() public {
        vm.expectRevert(StrategyEngine.StrategyNotExists.selector);
        strategyEngine.getStrategy(999);
    }

    function test_RevertWhen_CancelNonExistentStrategy() public {
        vm.prank(alice);
        vm.expectRevert(StrategyEngine.StrategyNotExists.selector);
        strategyEngine.cancelStrategy(999);
    }
}
