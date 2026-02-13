// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./interfaces/IStrategyEngine.sol";
import "./interfaces/IAgentAccount.sol";
import "./interfaces/external/AggregatorV3Interface.sol";

// 前向声明 SwapRouter 接口
interface ISwapRouterMinimal {
    struct SwapParams {
        address agentAccount;
        uint256 agentTokenId;
        address tokenIn;
        address tokenOut;
        uint256 amountIn;
        uint256 minAmountOut;
        uint8 routerType;
        uint24 feeTier;    // Uniswap V3 费率：0=默认3000
        bytes routerData;
    }

    function swap(SwapParams calldata params) external returns (uint256 amountOut);
}

/**
 * @title StrategyEngine
 * @notice 策略引擎合约
 * @dev 支持限价单、DCA、止盈止损等策略
 */
contract StrategyEngine is IStrategyEngine, Ownable, ReentrancyGuard {
    // ============ 状态变量 ============

    /// @notice SwapRouter 地址
    ISwapRouterMinimal public swapRouter;

    /// @notice 策略计数器
    uint256 private _nextStrategyId;

    /// @notice strategyId => Strategy 映射
    mapping(uint256 => Strategy) private _strategies;

    /// @notice 用户 => 策略 ID 列表
    mapping(address => uint256[]) private _userStrategies;

    /// @notice agentTokenId => 策略 ID 列表
    mapping(uint256 => uint256[]) private _agentStrategies;

    /// @notice 交易对 => Chainlink Price Feed 地址
    mapping(bytes32 => address) public priceFeeds;

    /// @notice Keeper 地址白名单
    mapping(address => bool) public keepers;

    // ============ 错误定义 ============

    error StrategyNotExists();
    error StrategyNotActive();
    error NotStrategyCreator();
    error ConditionNotMet();
    error InvalidInterval();
    error InvalidAmount();
    error ZeroAddress();
    error NotKeeper();
    error StalePrice();
    error InvalidPrice();
    error InsufficientBalance();
    error SwapRouterNotSet();
    error InvalidSlippage();
    error PriceFeedNotConfigured();

    // ============ 修饰符 ============

    modifier onlyKeeper() {
        if (!keepers[msg.sender] && msg.sender != owner()) {
            revert NotKeeper();
        }
        _;
    }

    modifier strategyExists(uint256 strategyId) {
        if (strategyId == 0 || strategyId >= _nextStrategyId) {
            revert StrategyNotExists();
        }
        _;
    }

    // ============ 构造函数 ============

    constructor() Ownable(msg.sender) {
        _nextStrategyId = 1;
    }

    // ============ 策略创建 ============

    /// @notice 默认滑点容忍度（50 = 0.5%）
    uint256 public constant DEFAULT_SLIPPAGE_BPS = 50;

    /// @notice 最大滑点容忍度（1000 = 10%）
    uint256 public constant MAX_SLIPPAGE_BPS = 1000;

    /**
     * @notice 创建策略
     * @param slippageBps 滑点容忍度（基点，50 = 0.5%）
     */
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
    ) external override returns (uint256 strategyId) {
        if (agentAccountAddress == address(0)) revert ZeroAddress();
        if (tokenIn == address(0) || tokenOut == address(0)) revert ZeroAddress();
        if (amountIn == 0) revert InvalidAmount();
        if (slippageBps > MAX_SLIPPAGE_BPS) revert InvalidSlippage();

        // DCA 策略必须有间隔
        if (strategyType == StrategyType.DCA && interval == 0) {
            revert InvalidInterval();
        }

        // 如果未设置滑点，使用默认值
        uint256 actualSlippage = slippageBps == 0 ? DEFAULT_SLIPPAGE_BPS : slippageBps;

        // 验证调用者是 AgentAccount 的 owner 或授权 agent
        IAgentAccount account = IAgentAccount(agentAccountAddress);
        require(
            msg.sender == account.owner() || account.isAuthorizedAgent(msg.sender),
            "Not authorized"
        );

        strategyId = _nextStrategyId++;

        _strategies[strategyId] = Strategy({
            strategyType: strategyType,
            agentAccountAddress: agentAccountAddress,
            agentTokenId: agentTokenId,
            tokenIn: tokenIn,
            tokenOut: tokenOut,
            amountIn: amountIn,
            targetPrice: targetPrice,
            interval: interval,
            lastExecuted: 0,
            maxExecutions: maxExecutions,
            executionCount: 0,
            slippageBps: actualSlippage,
            isActive: true,
            creator: msg.sender
        });

        _userStrategies[msg.sender].push(strategyId);
        _agentStrategies[agentTokenId].push(strategyId);

        emit StrategyCreated(strategyId, msg.sender, strategyType, agentAccountAddress);
    }

    /**
     * @notice 取消策略
     */
    function cancelStrategy(uint256 strategyId)
        external
        override
        strategyExists(strategyId)
    {
        Strategy storage strategy = _strategies[strategyId];

        if (!strategy.isActive) revert StrategyNotActive();

        // 只有创建者或 owner 可以取消
        if (msg.sender != strategy.creator && msg.sender != owner()) {
            revert NotStrategyCreator();
        }

        strategy.isActive = false;

        emit StrategyCancelled(strategyId);
    }

    // ============ 策略执行 ============

    /**
     * @notice 执行策略（Keeper 调用）
     */
    function executeStrategy(uint256 strategyId)
        external
        override
        nonReentrant
        onlyKeeper
        strategyExists(strategyId)
    {
        _executeStrategy(strategyId);
    }

    /**
     * @notice 执行策略（Chainlink Automation 接口）
     */
    function performUpkeep(bytes calldata performData) external override nonReentrant {
        uint256 strategyId = abi.decode(performData, (uint256));
        _executeStrategy(strategyId);
    }

    /**
     * @notice 检查策略是否可执行
     */
    function checkUpkeep(uint256 strategyId)
        external
        view
        override
        strategyExists(strategyId)
        returns (bool canExecute, bytes memory reason)
    {
        Strategy storage strategy = _strategies[strategyId];

        // 检查是否激活
        if (!strategy.isActive) {
            return (false, "Strategy not active");
        }

        // 检查执行次数
        if (strategy.maxExecutions > 0 && strategy.executionCount >= strategy.maxExecutions) {
            return (false, "Max executions reached");
        }

        // 检查余额
        uint256 balance = IERC20(strategy.tokenIn).balanceOf(strategy.agentAccountAddress);
        if (balance < strategy.amountIn) {
            return (false, "Insufficient balance");
        }

        // 根据策略类型检查条件
        if (strategy.strategyType == StrategyType.DCA) {
            // DCA：检查时间间隔
            if (block.timestamp < strategy.lastExecuted + strategy.interval) {
                return (false, "Interval not reached");
            }
            return (true, "");
        } else {
            // 价格相关策略：获取当前价格
            uint256 currentPrice = _getCurrentPrice(strategy.tokenIn, strategy.tokenOut);

            if (strategy.strategyType == StrategyType.LIMIT_ORDER) {
                // 限价单：价格低于或等于目标价时买入
                if (currentPrice <= strategy.targetPrice) {
                    return (true, "");
                }
                return (false, "Price not reached");
            } else if (strategy.strategyType == StrategyType.TAKE_PROFIT) {
                // 止盈：价格高于或等于目标价时卖出
                if (currentPrice >= strategy.targetPrice) {
                    return (true, "");
                }
                return (false, "Take profit not reached");
            } else if (strategy.strategyType == StrategyType.STOP_LOSS) {
                // 止损：价格低于或等于目标价时卖出
                if (currentPrice <= strategy.targetPrice) {
                    return (true, "");
                }
                return (false, "Stop loss not reached");
            }
        }

        return (false, "Unknown strategy type");
    }

    // ============ 查询函数 ============

    function getStrategy(uint256 strategyId)
        external
        view
        override
        strategyExists(strategyId)
        returns (Strategy memory)
    {
        return _strategies[strategyId];
    }

    function getUserStrategies(address user) external view override returns (uint256[] memory) {
        return _userStrategies[user];
    }

    function getAgentStrategies(uint256 agentTokenId) external view override returns (uint256[] memory) {
        return _agentStrategies[agentTokenId];
    }

    function totalStrategies() external view returns (uint256) {
        return _nextStrategyId - 1;
    }

    // ============ 管理函数 ============

    /**
     * @notice 设置 SwapRouter 地址
     */
    function setSwapRouter(address _swapRouter) external onlyOwner {
        if (_swapRouter == address(0)) revert ZeroAddress();
        swapRouter = ISwapRouterMinimal(_swapRouter);
    }

    /**
     * @notice 设置 Price Feed 地址
     * @param tokenIn 输入 token
     * @param tokenOut 输出 token
     * @param feed Chainlink Price Feed 地址
     */
    function setPriceFeed(address tokenIn, address tokenOut, address feed) external onlyOwner {
        bytes32 pairKey = _getPairKey(tokenIn, tokenOut);
        priceFeeds[pairKey] = feed;
    }

    /**
     * @notice 设置 Keeper 权限
     */
    function setKeeper(address keeper, bool authorized) external onlyOwner {
        keepers[keeper] = authorized;
    }

    // ============ 内部函数 ============

    /**
     * @notice 内部执行策略
     */
    function _executeStrategy(uint256 strategyId) internal {
        Strategy storage strategy = _strategies[strategyId];

        if (!strategy.isActive) revert StrategyNotActive();
        if (address(swapRouter) == address(0)) revert SwapRouterNotSet();

        // 检查执行次数
        if (strategy.maxExecutions > 0 && strategy.executionCount >= strategy.maxExecutions) {
            revert ConditionNotMet();
        }

        // 检查余额
        uint256 balance = IERC20(strategy.tokenIn).balanceOf(strategy.agentAccountAddress);
        if (balance < strategy.amountIn) revert InsufficientBalance();

        // 根据策略类型检查条件
        bool conditionMet = _checkCondition(strategy);
        if (!conditionMet) revert ConditionNotMet();

        // 通过 AgentAccount 执行 swap
        // 构造 approve 调用数据
        bytes memory approveData = abi.encodeWithSelector(
            IERC20.approve.selector,
            address(swapRouter),
            strategy.amountIn
        );

        // 通过 AgentAccount 执行 approve
        IAgentAccount(strategy.agentAccountAddress).execute(
            strategy.tokenIn,
            0,
            approveData
        );

        // 计算最小输出金额（使用 Chainlink 价格 + 滑点保护）
        uint256 minAmountOut = _calculateMinAmountOut(strategy);

        // 构造 swap 参数
        ISwapRouterMinimal.SwapParams memory swapParams = ISwapRouterMinimal.SwapParams({
            agentAccount: strategy.agentAccountAddress,
            agentTokenId: strategy.agentTokenId,
            tokenIn: strategy.tokenIn,
            tokenOut: strategy.tokenOut,
            amountIn: strategy.amountIn,
            minAmountOut: minAmountOut,
            routerType: 0, // 自动选择
            feeTier: 0,    // 使用默认 0.3%
            routerData: ""
        });

        // 执行 swap
        uint256 amountOut = swapRouter.swap(swapParams);

        // 更新策略状态
        strategy.lastExecuted = block.timestamp;
        strategy.executionCount++;

        // 如果达到最大执行次数，停用策略
        if (strategy.maxExecutions > 0 && strategy.executionCount >= strategy.maxExecutions) {
            strategy.isActive = false;
        }

        emit StrategyExecuted(strategyId, strategy.amountIn, amountOut, strategy.executionCount);
    }

    /**
     * @notice 检查策略条件
     */
    function _checkCondition(Strategy storage strategy) internal view returns (bool) {
        if (strategy.strategyType == StrategyType.DCA) {
            // DCA：检查时间间隔
            return block.timestamp >= strategy.lastExecuted + strategy.interval;
        }

        // 价格相关策略
        uint256 currentPrice = _getCurrentPrice(strategy.tokenIn, strategy.tokenOut);

        if (strategy.strategyType == StrategyType.LIMIT_ORDER) {
            return currentPrice <= strategy.targetPrice;
        } else if (strategy.strategyType == StrategyType.TAKE_PROFIT) {
            return currentPrice >= strategy.targetPrice;
        } else if (strategy.strategyType == StrategyType.STOP_LOSS) {
            return currentPrice <= strategy.targetPrice;
        }

        return false;
    }

    /**
     * @notice 获取当前价格
     * @dev 如果没有配置 price feed，会 revert
     */
    function _getCurrentPrice(address tokenIn, address tokenOut) internal view returns (uint256) {
        bytes32 pairKey = _getPairKey(tokenIn, tokenOut);
        address feedAddress = priceFeeds[pairKey];

        if (feedAddress == address(0)) {
            // 如果没有配置 price feed，尝试反向
            pairKey = _getPairKey(tokenOut, tokenIn);
            feedAddress = priceFeeds[pairKey];
        }

        // 没有配置 price feed，直接 revert
        if (feedAddress == address(0)) {
            revert PriceFeedNotConfigured();
        }

        AggregatorV3Interface feed = AggregatorV3Interface(feedAddress);

        (
            ,
            int256 answer,
            ,
            uint256 updatedAt,
        ) = feed.latestRoundData();

        // 检查价格是否过期（1小时）
        if (block.timestamp - updatedAt > 3600) revert StalePrice();
        if (answer <= 0) revert InvalidPrice();

        // 转换为 6 位精度
        uint8 decimals = feed.decimals();
        if (decimals > 6) {
            return uint256(answer) / (10 ** (decimals - 6));
        } else {
            return uint256(answer) * (10 ** (6 - decimals));
        }
    }

    /**
     * @notice 计算最小输出金额
     * @dev 使用 Chainlink 价格计算预期输出，然后应用滑点保护
     */
    function _calculateMinAmountOut(Strategy storage strategy) internal view returns (uint256) {
        bytes32 pairKey = _getPairKey(strategy.tokenIn, strategy.tokenOut);
        address feedAddress = priceFeeds[pairKey];

        // 如果没有配置 price feed，使用目标价格作为参考
        uint256 price;
        if (feedAddress == address(0)) {
            // 尝试反向
            pairKey = _getPairKey(strategy.tokenOut, strategy.tokenIn);
            feedAddress = priceFeeds[pairKey];
        }

        if (feedAddress != address(0)) {
            price = _getCurrentPrice(strategy.tokenIn, strategy.tokenOut);
        } else {
            // 对于 DCA 策略，如果没有 price feed，使用 1:1 假设
            // 对于价格相关策略，targetPrice 已经在 _checkCondition 中验证过
            price = strategy.targetPrice > 0 ? strategy.targetPrice : 1e6;
        }

        // 计算预期输出金额（假设 tokenIn 和 tokenOut 精度相同，都是 18）
        // expectedOut = amountIn * price / 1e6
        uint256 expectedOut = (strategy.amountIn * price) / 1e6;

        // 应用滑点保护：minAmountOut = expectedOut * (10000 - slippageBps) / 10000
        uint256 minAmountOut = (expectedOut * (10000 - strategy.slippageBps)) / 10000;

        return minAmountOut;
    }

    /**
     * @notice 获取交易对 key
     */
    function _getPairKey(address tokenIn, address tokenOut) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(tokenIn, tokenOut));
    }
}
