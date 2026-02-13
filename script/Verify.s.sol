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
 * @title Verify
 * @notice AgentSwap Protocol 部署验证脚本
 * @dev 验证所有合约部署正确并执行完整流程测试
 *
 * 使用方法：
 * 1. 设置环境变量指定网络
 *    export NETWORK=base-sepolia  或  export NETWORK=bsc-testnet
 * 2. 运行脚本
 *    forge script script/Verify.s.sol --rpc-url $BASE_SEPOLIA_RPC_URL --broadcast
 */
contract Verify is Script {
    // ============ 合约实例 ============
    AgentRegistry public agentRegistry;
    AgentRank public agentRank;
    AgentAccountFactory public accountFactory;
    SwapRouter public swapRouter;
    StrategyEngine public strategyEngine;
    AgentSwapFactory public agentSwapFactory;

    // ============ 验证结果 ============
    uint256 public passedTests;
    uint256 public failedTests;

    function run() external {
        // 获取配置
        string memory network = vm.envOr("NETWORK", string("base-sepolia"));
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console.log("========== AgentSwap Deployment Verification ==========");
        console.log("Network:", network);
        console.log("Verifier:", deployer);
        console.log("");

        // 加载合约地址
        _loadContracts(network);

        // ============ 阶段 1: 验证合约部署 ============
        console.log("========== Phase 1: Contract Deployment Verification ==========");
        _verifyContractDeployment();

        // ============ 阶段 2: 验证权限配置 ============
        console.log("");
        console.log("========== Phase 2: Permission Verification ==========");
        _verifyPermissions(deployer);

        // ============ 阶段 3: 完整流程测试 ============
        console.log("");
        console.log("========== Phase 3: End-to-End Flow Test ==========");
        vm.startBroadcast(deployerPrivateKey);
        _testFullFlow(deployer);
        vm.stopBroadcast();

        // ============ 输出结果 ============
        console.log("");
        console.log("========== Verification Results ==========");
        console.log("Passed:", passedTests);
        console.log("Failed:", failedTests);

        if (failedTests == 0) {
            console.log("Status: ALL TESTS PASSED");
        } else {
            console.log("Status: SOME TESTS FAILED");
        }
        console.log("==========================================");
    }

    function _loadContracts(string memory network) internal {
        // 从 JSON 文件读取地址（Foundry 不直接支持 JSON 解析，使用环境变量替代）
        // 实际部署时，建议从 deployments/xxx.json 手动提取地址设置为环境变量

        if (keccak256(bytes(network)) == keccak256(bytes("base-sepolia"))) {
            agentRegistry = AgentRegistry(vm.envAddress("AGENT_REGISTRY"));
            agentRank = AgentRank(vm.envAddress("AGENT_RANK"));
            accountFactory = AgentAccountFactory(vm.envAddress("AGENT_ACCOUNT_FACTORY"));
            swapRouter = SwapRouter(payable(vm.envAddress("SWAP_ROUTER")));
            strategyEngine = StrategyEngine(vm.envAddress("STRATEGY_ENGINE"));
            agentSwapFactory = AgentSwapFactory(vm.envAddress("AGENT_SWAP_FACTORY"));
        } else if (keccak256(bytes(network)) == keccak256(bytes("bsc-testnet"))) {
            agentRegistry = AgentRegistry(vm.envAddress("AGENT_REGISTRY"));
            agentRank = AgentRank(vm.envAddress("AGENT_RANK"));
            accountFactory = AgentAccountFactory(vm.envAddress("AGENT_ACCOUNT_FACTORY"));
            swapRouter = SwapRouter(payable(vm.envAddress("SWAP_ROUTER")));
            strategyEngine = StrategyEngine(vm.envAddress("STRATEGY_ENGINE"));
            agentSwapFactory = AgentSwapFactory(vm.envAddress("AGENT_SWAP_FACTORY"));
        } else {
            revert("Unsupported network");
        }

        console.log("Loaded contract addresses:");
        console.log("  AgentRegistry:", address(agentRegistry));
        console.log("  AgentRank:", address(agentRank));
        console.log("  AgentAccountFactory:", address(accountFactory));
        console.log("  SwapRouter:", address(swapRouter));
        console.log("  StrategyEngine:", address(strategyEngine));
        console.log("  AgentSwapFactory:", address(agentSwapFactory));
        console.log("");
    }

    function _verifyContractDeployment() internal {
        // 验证 AgentRegistry
        _test(
            "AgentRegistry.totalAgents() == 0",
            agentRegistry.totalAgents() == 0
        );

        // 验证 SwapRouter
        _test(
            "SwapRouter.feeRate() == 10 (0.1%)",
            swapRouter.feeRate() == 10
        );

        // 验证 StrategyEngine
        _test(
            "StrategyEngine.swapRouter() == SwapRouter",
            address(strategyEngine.swapRouter()) == address(swapRouter)
        );
    }

    function _verifyPermissions(address deployer) internal {
        // 验证 AgentRank ROUTER_ROLE
        bytes32 routerRole = agentRank.ROUTER_ROLE();
        _test(
            "AgentRank: SwapRouter has ROUTER_ROLE",
            agentRank.hasRole(routerRole, address(swapRouter))
        );

        // 验证 SwapRouter 授权
        _test(
            "SwapRouter: StrategyEngine is authorized",
            swapRouter.authorizedCallers(address(strategyEngine))
        );

        // 验证 SwapRouter feeCollector
        _test(
            "SwapRouter.feeCollector() == deployer",
            swapRouter.feeCollector() == deployer
        );

        // 验证 StrategyEngine keeper
        _test(
            "StrategyEngine: deployer is keeper",
            strategyEngine.keepers(deployer)
        );
    }

    function _testFullFlow(address deployer) internal {
        console.log("Testing end-to-end flow...");

        // 步骤 1: 注册 Agent
        console.log("  [1/3] Registering Agent...");
        string memory metadataURI = "https://example.com/agent-metadata.json";
        uint256 tokenId = agentRegistry.registerAgent(metadataURI);
        console.log("        Agent registered with tokenId:", tokenId);

        _test(
            "Agent registration successful",
            agentRegistry.isRegisteredAgent(tokenId)
        );

        // 步骤 2: 创建 AgentAccount
        console.log("  [2/3] Creating AgentAccount...");
        address agentAddress = deployer;  // 使用部署者作为 agent 地址
        // createAccount(owner, agent, agentTokenId, perTxLimit, dailyLimit, allowedTokens, additionalAgents)
        address[] memory emptyTokens = new address[](0);
        address[] memory emptyAgents = new address[](0);
        address accountAddress = accountFactory.createAccount(
            deployer,
            agentAddress,
            tokenId,
            0,  // perTxLimit (use default)
            0,  // dailyLimit (use default)
            emptyTokens,
            emptyAgents
        );
        console.log("        AgentAccount created at:", accountAddress);

        _test(
            "AgentAccount creation successful",
            accountAddress != address(0)
        );

        // 验证 AgentAccount 关联
        address storedAccount = accountFactory.getAccountByAgent(tokenId);
        _test(
            "AgentAccount correctly linked to tokenId",
            storedAccount == accountAddress
        );

        // 步骤 3: 验证 AgentAccount 属性
        console.log("  [3/3] Verifying AgentAccount properties...");
        IAgentAccount account = IAgentAccount(accountAddress);

        _test(
            "AgentAccount.owner() == deployer",
            account.owner() == deployer
        );

        _test(
            "AgentAccount.agentTokenId() == tokenId",
            account.agentTokenId() == tokenId
        );

        _test(
            "AgentAccount: agent is authorized",
            account.isAuthorizedAgent(agentAddress)
        );

        console.log("");
        console.log("  End-to-end flow test completed!");
    }

    function _test(string memory description, bool condition) internal {
        if (condition) {
            console.log(unicode"  ✓", description);
            passedTests++;
        } else {
            console.log(unicode"  ✗", description);
            failedTests++;
        }
    }
}
