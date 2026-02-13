// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/AgentRank.sol";

/**
 * @title AgentRankTest
 * @notice AgentRank 合约测试
 */
contract AgentRankTest is Test {
    AgentRank public agentRank;

    address public router = makeAddr("router");
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    uint256 constant AGENT_TOKEN_ID = 1;

    function setUp() public {
        agentRank = new AgentRank();
        // 授权 router 角色
        agentRank.grantRouterRole(router);
    }

    // ============ 交易记录测试 ============

    function test_RecordTrade() public {
        vm.prank(router);
        agentRank.recordTrade(AGENT_TOKEN_ID, alice, true);

        IAgentRank.ReputationData memory data = agentRank.getReputationData(AGENT_TOKEN_ID);
        assertEq(data.totalTrades, 1);
        assertEq(data.successfulTrades, 1);
        assertTrue(agentRank.hasTradedWith(AGENT_TOKEN_ID, alice));
    }

    function test_RecordMultipleTrades() public {
        vm.startPrank(router);

        // 记录 5 笔成功交易
        for (uint256 i = 0; i < 5; i++) {
            agentRank.recordTrade(AGENT_TOKEN_ID, alice, true);
        }

        // 记录 2 笔失败交易
        agentRank.recordTrade(AGENT_TOKEN_ID, bob, false);
        agentRank.recordTrade(AGENT_TOKEN_ID, bob, false);

        vm.stopPrank();

        IAgentRank.ReputationData memory data = agentRank.getReputationData(AGENT_TOKEN_ID);
        assertEq(data.totalTrades, 7);
        assertEq(data.successfulTrades, 5);
    }

    function test_RevertWhen_RecordTradeNotRouter() public {
        vm.prank(alice);
        vm.expectRevert();
        agentRank.recordTrade(AGENT_TOKEN_ID, alice, true);
    }

    // ============ 评价测试 ============

    function test_SubmitReview() public {
        // 先记录交易
        vm.prank(router);
        agentRank.recordTrade(AGENT_TOKEN_ID, alice, true);

        // 提交评价
        vm.prank(alice);
        agentRank.submitReview(AGENT_TOKEN_ID, 80, "Great agent!");

        IAgentRank.ReputationData memory data = agentRank.getReputationData(AGENT_TOKEN_ID);
        assertEq(data.reviewCount, 1);
        assertEq(data.totalScore, 80);

        assertTrue(agentRank.hasReviewed(AGENT_TOKEN_ID, alice));
    }

    function test_RevertWhen_ReviewWithoutTrade() public {
        vm.prank(alice);
        vm.expectRevert(AgentRank.NotTradedWith.selector);
        agentRank.submitReview(AGENT_TOKEN_ID, 80, "No trade");
    }

    function test_RevertWhen_ReviewTwice() public {
        vm.prank(router);
        agentRank.recordTrade(AGENT_TOKEN_ID, alice, true);

        vm.startPrank(alice);
        agentRank.submitReview(AGENT_TOKEN_ID, 80, "First review");

        vm.expectRevert(AgentRank.AlreadyReviewed.selector);
        agentRank.submitReview(AGENT_TOKEN_ID, 90, "Second review");
        vm.stopPrank();
    }

    function test_RevertWhen_InvalidScore() public {
        vm.prank(router);
        agentRank.recordTrade(AGENT_TOKEN_ID, alice, true);

        vm.prank(alice);
        vm.expectRevert(AgentRank.InvalidScore.selector);
        agentRank.submitReview(AGENT_TOKEN_ID, 0, "Invalid");

        vm.prank(alice);
        vm.expectRevert(AgentRank.InvalidScore.selector);
        agentRank.submitReview(AGENT_TOKEN_ID, 101, "Invalid");
    }

    // ============ 信誉分测试 ============

    function test_GetReputation() public {
        vm.startPrank(router);

        // 记录 5 笔交易（满足最低要求）
        for (uint256 i = 0; i < 5; i++) {
            address trader = address(uint160(i + 1000));
            agentRank.recordTrade(AGENT_TOKEN_ID, trader, true);
        }

        vm.stopPrank();

        // 计算信誉分
        // 成功率 = 100%, 没有评价默认 50 分
        // 信誉分 = (100 * 60 + 50 * 40) / 100 = 80
        uint256 reputation = agentRank.getReputation(AGENT_TOKEN_ID);
        assertEq(reputation, 80);
    }

    function test_GetReputation_NotEnoughTrades() public {
        vm.prank(router);
        agentRank.recordTrade(AGENT_TOKEN_ID, alice, true);

        // 交易次数不足，返回 0
        uint256 reputation = agentRank.getReputation(AGENT_TOKEN_ID);
        assertEq(reputation, 0);
        assertFalse(agentRank.hasEnoughTrades(AGENT_TOKEN_ID));
    }

    function test_GetReputation_WithReviews() public {
        vm.startPrank(router);

        // 记录 5 笔成功交易
        for (uint256 i = 0; i < 5; i++) {
            address trader = address(uint160(i + 1000));
            agentRank.recordTrade(AGENT_TOKEN_ID, trader, true);
        }

        vm.stopPrank();

        // 提交评价
        vm.prank(address(1000));
        agentRank.submitReview(AGENT_TOKEN_ID, 90, "Excellent!");

        vm.prank(address(1001));
        agentRank.submitReview(AGENT_TOKEN_ID, 70, "Good");

        // 计算信誉分
        // 成功率 = 100% = 100
        // 平均评分 = (90 + 70) / 2 = 80
        // 信誉分 = (100 * 60 + 80 * 40) / 100 = 92
        uint256 reputation = agentRank.getReputation(AGENT_TOKEN_ID);
        assertEq(reputation, 92);
    }

    function test_GetReputation_PartialSuccess() public {
        vm.startPrank(router);

        // 记录 3 笔成功，2 笔失败
        agentRank.recordTrade(AGENT_TOKEN_ID, alice, true);
        agentRank.recordTrade(AGENT_TOKEN_ID, bob, true);
        agentRank.recordTrade(AGENT_TOKEN_ID, address(1), true);
        agentRank.recordTrade(AGENT_TOKEN_ID, address(2), false);
        agentRank.recordTrade(AGENT_TOKEN_ID, address(3), false);

        vm.stopPrank();

        // 成功率 = 3/5 = 60%
        // 没有评价，默认 50 分
        // 信誉分 = (60 * 60 + 50 * 40) / 100 = 56
        uint256 reputation = agentRank.getReputation(AGENT_TOKEN_ID);
        assertEq(reputation, 56);
    }

    // ============ 查询测试 ============

    function test_GetReviews() public {
        vm.prank(router);
        agentRank.recordTrade(AGENT_TOKEN_ID, alice, true);

        vm.prank(alice);
        agentRank.submitReview(AGENT_TOKEN_ID, 85, "Very good!");

        IAgentRank.Review[] memory reviews = agentRank.getReviews(AGENT_TOKEN_ID);
        assertEq(reviews.length, 1);
        assertEq(reviews[0].reviewer, alice);
        assertEq(reviews[0].score, 85);
        assertEq(reviews[0].comment, "Very good!");
    }

    // ============ 权限测试 ============

    function test_GrantRevokeRouterRole() public {
        address newRouter = makeAddr("newRouter");

        agentRank.grantRouterRole(newRouter);
        assertTrue(agentRank.hasRole(agentRank.ROUTER_ROLE(), newRouter));

        agentRank.revokeRouterRole(newRouter);
        assertFalse(agentRank.hasRole(agentRank.ROUTER_ROLE(), newRouter));
    }
}
