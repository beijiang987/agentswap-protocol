// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console.sol";
import "../src/AgentRegistry.sol";
import "../src/AgentRank.sol";
import "../src/AgentAccountFactory.sol";
import "../src/SwapRouter.sol";
import "../src/StrategyEngine.sol";
import "../src/AgentSwapFactory.sol";

/**
 * @title DeployBase
 * @notice AgentSwap Protocol Base Sepolia Testnet 部署脚本
 * @dev 部署顺序：
 *      1. AgentRegistry
 *      2. AgentRank
 *      3. AgentAccountFactory
 *      4. SwapRouter
 *      5. StrategyEngine
 *      6. AgentSwapFactory
 *
 * 部署命令：
 * source .env && forge script script/DeployBase.s.sol --rpc-url $BASE_SEPOLIA_RPC_URL --broadcast --verify
 */
contract DeployBase is Script {
    // ============ 合约实例 ============
    AgentRegistry public agentRegistry;
    AgentRank public agentRank;
    AgentAccountFactory public accountFactory;
    SwapRouter public swapRouter;
    StrategyEngine public strategyEngine;
    AgentSwapFactory public agentSwapFactory;

    // ============ Base Sepolia 配置 ============
    // Chainlink ETH/USD Price Feed
    address constant PRICE_FEED = 0x4Adc67D868fC17D5e62fd79aAd70b447a8C40cd3;
    // 1inch Router
    address constant ONE_INCH_ROUTER = 0x1111111254EEB25477B68fb85Ed929f73A960582;
    // Uniswap V3 SwapRouter02 (Base Sepolia)
    address constant UNISWAP_V3_ROUTER = 0x94cC0AaC535CCDB3C01d6787D6413C739ae12bc4;

    function run() external {
        // 获取私钥
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console.log("========== Base Sepolia Deployment ==========");
        console.log("Deployer:", deployer);
        console.log("Chain ID:", block.chainid);
        console.log("");

        vm.startBroadcast(deployerPrivateKey);

        // 1. 部署 AgentRegistry
        agentRegistry = new AgentRegistry();
        console.log("[1/6] AgentRegistry deployed at:", address(agentRegistry));

        // 2. 部署 AgentRank
        agentRank = new AgentRank();
        console.log("[2/6] AgentRank deployed at:", address(agentRank));

        // 3. 部署 AgentAccountFactory
        accountFactory = new AgentAccountFactory(
            address(agentRegistry),
            PRICE_FEED
        );
        console.log("[3/6] AgentAccountFactory deployed at:", address(accountFactory));

        // 4. 部署 SwapRouter
        swapRouter = new SwapRouter(
            address(agentRegistry),
            address(agentRank),
            ONE_INCH_ROUTER,
            UNISWAP_V3_ROUTER,
            deployer  // feeCollector 设为部署者
        );
        console.log("[4/6] SwapRouter deployed at:", address(swapRouter));

        // 5. 部署 StrategyEngine
        strategyEngine = new StrategyEngine();
        console.log("[5/6] StrategyEngine deployed at:", address(strategyEngine));

        // 6. 部署 AgentSwapFactory
        agentSwapFactory = new AgentSwapFactory(
            address(agentRegistry),
            address(accountFactory),
            address(strategyEngine),
            address(swapRouter)
        );
        console.log("[6/6] AgentSwapFactory deployed at:", address(agentSwapFactory));

        // ============ 部署后配置 ============
        console.log("");
        console.log("========== Post-Deployment Configuration ==========");

        // AgentRank 授权 SwapRouter 记录交易
        agentRank.grantRouterRole(address(swapRouter));
        console.log("[Config] AgentRank granted ROUTER_ROLE to SwapRouter");

        // SwapRouter 授权 StrategyEngine 调用
        swapRouter.setAuthorizedCaller(address(strategyEngine), true);
        console.log("[Config] SwapRouter authorized StrategyEngine");

        // SwapRouter 授权 AgentSwapFactory 设置 authorizedCaller
        swapRouter.setAuthorizedFactory(address(agentSwapFactory), true);
        console.log("[Config] SwapRouter authorized AgentSwapFactory as Factory");

        // StrategyEngine 设置 SwapRouter
        strategyEngine.setSwapRouter(address(swapRouter));
        console.log("[Config] StrategyEngine set SwapRouter");

        // StrategyEngine 设置 keeper
        strategyEngine.setKeeper(deployer, true);
        console.log("[Config] StrategyEngine set keeper:", deployer);

        vm.stopBroadcast();

        // 输出部署摘要
        _printSummary(deployer);

        // 写入 JSON 文件
        _writeDeploymentJson();
    }

    function _printSummary(address deployer) internal view {
        console.log("");
        console.log("========== Deployment Summary (Base Sepolia) ==========");
        console.log("Network:            Base Sepolia Testnet");
        console.log("Chain ID:           84532");
        console.log("Deployer:          ", deployer);
        console.log("");
        console.log("Contract Addresses:");
        console.log("  AgentRegistry:      ", address(agentRegistry));
        console.log("  AgentRank:          ", address(agentRank));
        console.log("  AgentAccountFactory:", address(accountFactory));
        console.log("  SwapRouter:         ", address(swapRouter));
        console.log("  StrategyEngine:     ", address(strategyEngine));
        console.log("  AgentSwapFactory:   ", address(agentSwapFactory));
        console.log("");
        console.log("External Addresses:");
        console.log("  Chainlink ETH/USD:  ", PRICE_FEED);
        console.log("  1inch Router:       ", ONE_INCH_ROUTER);
        console.log("  Uniswap V3 Router:  ", UNISWAP_V3_ROUTER);
        console.log("  Fee Collector:      ", deployer);
        console.log("=====================================================");
    }

    function _writeDeploymentJson() internal {
        // 创建 JSON 内容
        string memory json = string.concat(
            '{\n',
            '  "network": "base-sepolia",\n',
            '  "chainId": 84532,\n',
            '  "contracts": {\n',
            '    "AgentRegistry": "', vm.toString(address(agentRegistry)), '",\n',
            '    "AgentRank": "', vm.toString(address(agentRank)), '",\n',
            '    "AgentAccountFactory": "', vm.toString(address(accountFactory)), '",\n',
            '    "SwapRouter": "', vm.toString(address(swapRouter)), '",\n',
            '    "StrategyEngine": "', vm.toString(address(strategyEngine)), '",\n',
            '    "AgentSwapFactory": "', vm.toString(address(agentSwapFactory)), '"\n',
            '  },\n',
            '  "external": {\n',
            '    "priceFeed": "', vm.toString(PRICE_FEED), '",\n',
            '    "oneInchRouter": "', vm.toString(ONE_INCH_ROUTER), '",\n',
            '    "uniswapV3Router": "', vm.toString(UNISWAP_V3_ROUTER), '"\n',
            '  }\n',
            '}'
        );

        // 确保目录存在并写入文件
        vm.writeFile("deployments/base-sepolia.json", json);
        console.log("");
        console.log("Deployment addresses written to: deployments/base-sepolia.json");
    }
}
