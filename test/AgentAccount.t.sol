// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/AgentRegistry.sol";
import "../src/AgentAccount.sol";
import "../src/AgentAccountFactory.sol";
import "./mocks/MockERC20.sol";
import "./mocks/MockPriceFeed.sol";

/**
 * @title AgentAccountTest
 * @notice AgentAccount 合约测试
 */
contract AgentAccountTest is Test {
    AgentRegistry public registry;
    AgentAccountFactory public factory;
    MockERC20 public token;
    MockPriceFeed public priceFeed;

    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    address public agent = makeAddr("agent");

    uint256 public agentTokenId;
    address public accountAddress;

    function setUp() public {
        // 部署合约
        registry = new AgentRegistry();
        priceFeed = new MockPriceFeed(2000e8, 8); // ETH = $2000
        factory = new AgentAccountFactory(address(registry), address(priceFeed));

        token = new MockERC20("Test Token", "TEST", 18);

        // 注册 Agent
        vm.prank(alice);
        agentTokenId = registry.registerAgent("ipfs://test");

        // 创建账户
        address[] memory emptyTokens = new address[](0);
        address[] memory emptyAgents = new address[](0);
        vm.prank(alice);
        accountAddress = factory.createAccount(
            alice,
            agent,
            agentTokenId,
            0,  // perTxLimit (use default)
            0,  // dailyLimit (use default)
            emptyTokens,
            emptyAgents
        );
    }

    // ============ 初始化测试 ============

    function test_AccountInitialized() public view {
        AgentAccount account = AgentAccount(payable(accountAddress));

        assertEq(account.owner(), alice);
        assertEq(account.agentTokenId(), agentTokenId);
        assertTrue(account.isAuthorizedAgent(agent));
    }

    // ============ 权限测试 ============

    function test_SetAgentAuthorization() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        // 只有 owner 可以设置
        vm.prank(alice);
        account.setAgentAuthorization(bob, true);

        assertTrue(account.isAuthorizedAgent(bob));

        vm.prank(alice);
        account.setAgentAuthorization(bob, false);

        assertFalse(account.isAuthorizedAgent(bob));
    }

    function test_RevertWhen_SetAgentNotOwner() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        vm.prank(bob);
        vm.expectRevert(AgentAccount.NotOwner.selector);
        account.setAgentAuthorization(bob, true);
    }

    // ============ 执行测试 ============

    function test_ExecuteByOwner() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        // 给账户一些 token
        token.mint(accountAddress, 1000e18);

        // Owner 执行转账
        bytes memory data = abi.encodeWithSelector(
            IERC20.transfer.selector,
            bob,
            100e18
        );

        vm.prank(alice);
        (bool success,) = account.execute(address(token), 0, data);

        assertTrue(success);
        assertEq(token.balanceOf(bob), 100e18);
    }

    function test_ExecuteByAgent() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        token.mint(accountAddress, 1000e18);

        bytes memory data = abi.encodeWithSelector(
            IERC20.transfer.selector,
            bob,
            100e18
        );

        // Agent 也可以执行（但受限额限制）
        vm.prank(agent);
        (bool success,) = account.execute(address(token), 0, data);

        assertTrue(success);
        assertEq(token.balanceOf(bob), 100e18);
    }

    function test_RevertWhen_ExecuteNotAuthorized() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        vm.prank(bob);
        vm.expectRevert(AgentAccount.NotAuthorized.selector);
        account.execute(address(token), 0, "");
    }

    // ============ 限额测试 ============

    function test_UpdateLimits() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        vm.prank(alice);
        account.updateLimits(500e8, 5000e8);

        assertEq(account.perTxLimitUSD(), 500e8);
        assertEq(account.dailyLimitUSD(), 5000e8);
    }

    // ============ Token 白名单测试 ============

    function test_UpdateTokenWhitelist() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        vm.prank(alice);
        account.updateTokenWhitelist(address(token), true);

        assertTrue(account.isTokenAllowed(address(token)));

        vm.prank(alice);
        account.updateTokenWhitelist(address(token), false);

        assertFalse(account.isTokenAllowed(address(token)));
    }

    function test_BatchUpdateTokenWhitelist() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        MockERC20 token2 = new MockERC20("Token2", "TK2", 18);

        address[] memory tokens = new address[](2);
        tokens[0] = address(token);
        tokens[1] = address(token2);

        vm.prank(alice);
        account.batchUpdateTokenWhitelist(tokens, true);

        assertTrue(account.isTokenAllowed(address(token)));
        assertTrue(account.isTokenAllowed(address(token2)));
    }

    // ============ 紧急提取测试 ============

    function test_EmergencyWithdrawETH() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        // 给账户发送 ETH
        vm.deal(accountAddress, 1 ether);

        uint256 bobBalanceBefore = bob.balance;

        vm.prank(alice);
        account.emergencyWithdrawETH(0.5 ether, payable(bob));

        assertEq(bob.balance, bobBalanceBefore + 0.5 ether);
    }

    function test_EmergencyWithdrawToken() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        token.mint(accountAddress, 1000e18);

        vm.prank(alice);
        account.emergencyWithdrawToken(address(token), 500e18, bob);

        assertEq(token.balanceOf(bob), 500e18);
        assertEq(token.balanceOf(accountAddress), 500e18);
    }

    function test_RevertWhen_EmergencyWithdrawNotOwner() public {
        AgentAccount account = AgentAccount(payable(accountAddress));

        vm.deal(accountAddress, 1 ether);

        vm.prank(bob);
        vm.expectRevert(AgentAccount.NotOwner.selector);
        account.emergencyWithdrawETH(0.5 ether, payable(bob));
    }

    // ============ Factory 测试 ============

    function test_FactoryCreateAccount() public view {
        assertEq(factory.getAccountByAgent(agentTokenId), accountAddress);
        assertEq(factory.getAgentByAccount(accountAddress), agentTokenId);
    }

    function test_RevertWhen_CreateDuplicateAccount() public {
        address[] memory emptyTokens = new address[](0);
        address[] memory emptyAgents = new address[](0);
        vm.prank(alice);
        vm.expectRevert(AgentAccountFactory.AccountAlreadyExists.selector);
        factory.createAccount(
            alice,
            agent,
            agentTokenId,
            0,
            0,
            emptyTokens,
            emptyAgents
        );
    }
}
