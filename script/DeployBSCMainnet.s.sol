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
 * @title DeployBSCMainnet
 * @notice AgentSwap Protocol BSC Mainnet 部署脚本
 *
 * 部署前安全检查清单：
 * - [ ] Testnet 完整流程测试通过
 * - [ ] 所有合约已通过 100 个单元测试
 * - [ ] 安全审计 12 项问题已修复
 * - [ ] 部署钱包余额充足（建议 > 0.5 BNB）
 * - [ ] feeCollector 地址确认
 * - [ ] 多签钱包准备好（后续转移 owner）
 *
 * 部署命令：
 * # Dry Run（先测试）
 * source .env && forge script script/DeployBSCMainnet.s.sol --rpc-url $BSC_RPC_URL --dry-run
 *
 * # 实际部署
 * source .env && forge script script/DeployBSCMainnet.s.sol --rpc-url $BSC_RPC_URL --broadcast --verify
 */
contract DeployBSCMainnet is Script {
    // ============ 合约实例 ============
    AgentRegistry public agentRegistry;
    AgentRank public agentRank;
    AgentAccountFactory public accountFactory;
    SwapRouter public swapRouter;
    StrategyEngine public strategyEngine;
    AgentSwapFactory public agentSwapFactory;

    // ============ BSC Mainnet 配置 ============
    // Chainlink BNB/USD Price Feed
    address constant PRICE_FEED = 0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE;
    // 1inch Router
    address constant ONE_INCH_ROUTER = 0x1111111254EEB25477B68fb85Ed929f73A960582;
    // PancakeSwap V3 SwapRouter
    address constant PANCAKESWAP_V3_ROUTER = 0x13f4EA83D0bd40E75C8222255bc855a974568Dd4;
    // Chain ID
    uint256 constant CHAIN_ID = 56;

    function run() external {
        // 验证链 ID
        require(block.chainid == CHAIN_ID, "Wrong chain! Expected BSC Mainnet (56)");

        // 获取私钥
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        address feeCollector = vm.envOr("FEE_COLLECTOR", deployer);

        console.log("========== BSC Mainnet Deployment ==========");
        console.log("MAINNET DEPLOYMENT - PROCEED WITH CAUTION!");
        console.log("");
        console.log("Deployer:", deployer);
        console.log("Fee Collector:", feeCollector);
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
            PANCAKESWAP_V3_ROUTER,
            feeCollector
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
        _printSummary(deployer, feeCollector);

        // 写入 JSON 文件
        _writeDeploymentJson(feeCollector);
    }

    function _printSummary(address deployer, address feeCollector) internal view {
        console.log("");
        console.log("========== Deployment Summary (BSC Mainnet) ==========");
        console.log("Network:            BSC Mainnet");
        console.log("Chain ID:           56");
        console.log("Deployer:          ", deployer);
        console.log("Fee Collector:     ", feeCollector);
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
        console.log("  Chainlink BNB/USD:    ", PRICE_FEED);
        console.log("  1inch Router:         ", ONE_INCH_ROUTER);
        console.log("  PancakeSwap V3 Router:", PANCAKESWAP_V3_ROUTER);
        console.log("");
        console.log("IMPORTANT: Transfer ownership to multisig after verification!");
        console.log("=====================================================");
    }

    function _writeDeploymentJson(address feeCollector) internal {
        string memory json = string.concat(
            '{\n',
            '  "network": "bsc-mainnet",\n',
            '  "chainId": 56,\n',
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
            '    "pancakeSwapV3Router": "', vm.toString(PANCAKESWAP_V3_ROUTER), '"\n',
            '  },\n',
            '  "config": {\n',
            '    "feeCollector": "', vm.toString(feeCollector), '"\n',
            '  }\n',
            '}'
        );

        vm.writeFile("deployments/bsc-mainnet.json", json);
        console.log("");
        console.log("Deployment addresses written to: deployments/bsc-mainnet.json");
    }
}
