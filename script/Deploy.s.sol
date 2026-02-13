// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/AgentRegistry.sol";
import "../src/AgentRank.sol";
import "../src/AgentAccountFactory.sol";
import "../src/SwapRouter.sol";
import "../src/StrategyEngine.sol";
import "../src/AgentSwapFactory.sol";

/**
 * @title Deploy
 * @notice AgentSwap Protocol 部署脚本
 * @dev 部署顺序：
 *      1. AgentRegistry
 *      2. AgentRank
 *      3. AgentAccountFactory
 *      4. SwapRouter
 *      5. StrategyEngine
 *      6. AgentSwapFactory
 */
contract Deploy is Script {
    // ============ 部署地址 ============

    AgentRegistry public agentRegistry;
    AgentRank public agentRank;
    AgentAccountFactory public accountFactory;
    SwapRouter public swapRouter;
    StrategyEngine public strategyEngine;
    AgentSwapFactory public agentSwapFactory;

    // ============ 配置 ============

    struct ChainConfig {
        address priceFeed;          // Chainlink ETH/USD 或 BNB/USD
        address oneInchRouter;      // 1inch Router
        address uniswapV3Router;    // Uniswap V3 或 PancakeSwap V3 Router
    }

    function run() external {
        // 获取链配置
        ChainConfig memory config = getChainConfig();

        // 获取部署者地址
        address deployer = vm.envAddress("DEPLOYER_ADDRESS");
        address feeCollector = vm.envOr("FEE_COLLECTOR", deployer);

        vm.startBroadcast(vm.envUint("PRIVATE_KEY"));

        // 1. 部署 AgentRegistry
        agentRegistry = new AgentRegistry();
        console.log("AgentRegistry deployed at:", address(agentRegistry));

        // 2. 部署 AgentRank
        agentRank = new AgentRank();
        console.log("AgentRank deployed at:", address(agentRank));

        // 3. 部署 AgentAccountFactory
        accountFactory = new AgentAccountFactory(
            address(agentRegistry),
            config.priceFeed
        );
        console.log("AgentAccountFactory deployed at:", address(accountFactory));

        // 4. 部署 SwapRouter
        swapRouter = new SwapRouter(
            address(agentRegistry),
            address(agentRank),
            config.oneInchRouter,
            config.uniswapV3Router,
            feeCollector
        );
        console.log("SwapRouter deployed at:", address(swapRouter));

        // 5. 部署 StrategyEngine
        strategyEngine = new StrategyEngine();
        strategyEngine.setSwapRouter(address(swapRouter));
        console.log("StrategyEngine deployed at:", address(strategyEngine));

        // 6. 部署 AgentSwapFactory
        agentSwapFactory = new AgentSwapFactory(
            address(agentRegistry),
            address(accountFactory),
            address(strategyEngine),
            address(swapRouter)
        );
        console.log("AgentSwapFactory deployed at:", address(agentSwapFactory));

        // ============ 配置权限 ============

        // SwapRouter 授权 StrategyEngine 调用
        swapRouter.setAuthorizedCaller(address(strategyEngine), true);
        console.log("SwapRouter authorized StrategyEngine");

        // SwapRouter 授权 AgentSwapFactory 设置 authorizedCaller
        swapRouter.setAuthorizedFactory(address(agentSwapFactory), true);
        console.log("SwapRouter authorized AgentSwapFactory as Factory");

        // AgentRank 授权 SwapRouter 记录交易
        agentRank.grantRouterRole(address(swapRouter));
        console.log("AgentRank granted ROUTER_ROLE to SwapRouter");

        // StrategyEngine 设置 keeper（deployer 默认为 keeper）
        strategyEngine.setKeeper(deployer, true);
        console.log("StrategyEngine set keeper:", deployer);

        vm.stopBroadcast();

        // 输出部署摘要
        console.log("\n========== Deployment Summary ==========");
        console.log("AgentRegistry:      ", address(agentRegistry));
        console.log("AgentRank:          ", address(agentRank));
        console.log("AgentAccountFactory:", address(accountFactory));
        console.log("SwapRouter:         ", address(swapRouter));
        console.log("StrategyEngine:     ", address(strategyEngine));
        console.log("AgentSwapFactory:   ", address(agentSwapFactory));
        console.log("=========================================\n");
    }

    function getChainConfig() internal view returns (ChainConfig memory) {
        uint256 chainId = block.chainid;

        // Base Mainnet
        if (chainId == 8453) {
            return ChainConfig({
                priceFeed: 0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70,      // ETH/USD
                oneInchRouter: 0x1111111254EEB25477B68fb85Ed929f73A960582,   // 1inch Router
                uniswapV3Router: 0x2626664c2603336E57B271c5C0b26F421741e481  // Uniswap V3 SwapRouter02
            });
        }

        // Base Sepolia Testnet
        if (chainId == 84532) {
            return ChainConfig({
                priceFeed: address(0),  // 测试网可能没有
                oneInchRouter: address(0),
                uniswapV3Router: address(0)
            });
        }

        // BSC Mainnet
        if (chainId == 56) {
            return ChainConfig({
                priceFeed: 0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE,      // BNB/USD
                oneInchRouter: 0x1111111254EEB25477B68fb85Ed929f73A960582,   // 1inch Router
                uniswapV3Router: 0x13f4EA83D0bd40E75C8222255bc855a974568Dd4  // PancakeSwap V3 SwapRouter
            });
        }

        // BSC Testnet
        if (chainId == 97) {
            return ChainConfig({
                priceFeed: address(0),
                oneInchRouter: address(0),
                uniswapV3Router: address(0)
            });
        }

        // Anvil / Hardhat 本地测试
        if (chainId == 31337) {
            return ChainConfig({
                priceFeed: address(0),
                oneInchRouter: address(0),
                uniswapV3Router: address(0)
            });
        }

        revert("Unsupported chain");
    }
}
