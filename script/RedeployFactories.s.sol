// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "forge-std/console.sol";
import "../src/AgentAccountFactory.sol";
import "../src/AgentSwapFactory.sol";

/**
 * @title RedeployFactories
 * @notice 重新部署 AgentAccountFactory 和 AgentSwapFactory
 * @dev 修复 initialize() 参数问题后的更新部署
 *
 * 部署命令：
 * source .env && forge script script/RedeployFactories.s.sol --rpc-url $BASE_SEPOLIA_RPC_URL --broadcast
 */
contract RedeployFactories is Script {
    // ============ 已部署的合约地址 ============
    address constant AGENT_REGISTRY = 0x8206BD16d377311b439f54Ce761e9FeF04Fe3e26;
    address constant AGENT_RANK = 0x7C1020fC5Ba2EebFe7cb5A386a3d0Cd48c824F99;
    address constant SWAP_ROUTER = 0xF8541220e6E84e94f5a90cd5bE1aC5FcB5928B43;
    address constant STRATEGY_ENGINE = 0xD8dE5e1883eD685374F12A7c3f80975cCc9c6591;

    // Base Sepolia - 没有可用的 Chainlink Price Feed，使用 address(0)
    address constant PRICE_FEED = address(0);

    // ============ 新部署的合约 ============
    AgentAccountFactory public accountFactory;
    AgentSwapFactory public agentSwapFactory;

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console.log("========== Redeploy Factories (Base Sepolia) ==========");
        console.log("Deployer:", deployer);
        console.log("");
        console.log("Existing contracts:");
        console.log("  AgentRegistry:   ", AGENT_REGISTRY);
        console.log("  AgentRank:       ", AGENT_RANK);
        console.log("  SwapRouter:      ", SWAP_ROUTER);
        console.log("  StrategyEngine:  ", STRATEGY_ENGINE);
        console.log("");

        vm.startBroadcast(deployerPrivateKey);

        // 1. 部署新的 AgentAccountFactory
        accountFactory = new AgentAccountFactory(
            AGENT_REGISTRY,
            PRICE_FEED
        );
        console.log("[1/2] AgentAccountFactory deployed at:", address(accountFactory));

        // 2. 部署新的 AgentSwapFactory（带 StrategyEngine 和 SwapRouter 参数）
        agentSwapFactory = new AgentSwapFactory(
            AGENT_REGISTRY,
            address(accountFactory),
            STRATEGY_ENGINE,
            SWAP_ROUTER
        );
        console.log("[2/2] AgentSwapFactory deployed at:", address(agentSwapFactory));

        // 3. 授权 AgentSwapFactory 设置 authorizedCaller
        // 注意：需要 SwapRouter owner 手动执行
        console.log("");
        console.log("IMPORTANT: Run this command to authorize AgentSwapFactory:");
        console.log("cast send <SwapRouter> 'setAuthorizedFactory(address,bool)' <AgentSwapFactory> true");
        console.log("SwapRouter:", SWAP_ROUTER);
        console.log("AgentSwapFactory:", address(agentSwapFactory));

        vm.stopBroadcast();

        // 输出部署摘要
        console.log("");
        console.log("========== Deployment Summary ==========");
        console.log("New Contracts:");
        console.log("  AgentAccountFactory:", address(accountFactory));
        console.log("  AgentSwapFactory:   ", address(agentSwapFactory));
        console.log("");
        console.log("Update these addresses in:");
        console.log("  - frontend/src/config/wagmi.ts");
        console.log("  - sdk/src/config/addresses.ts");
        console.log("  - subgraph/subgraph.yaml");
        console.log("  - keeper/src/config.ts");
        console.log("=========================================");
    }
}
