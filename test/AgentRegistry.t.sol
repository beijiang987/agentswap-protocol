// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/AgentRegistry.sol";
import "../src/interfaces/IAgentRegistry.sol";

/**
 * @title AgentRegistryTest
 * @notice AgentRegistry 合约测试
 */
contract AgentRegistryTest is Test {
    AgentRegistry public registry;

    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    string constant METADATA_URI = "ipfs://QmTest123";
    string constant NEW_METADATA_URI = "ipfs://QmTest456";

    // ============ 事件定义（用于测试） ============

    event AgentRegistered(uint256 indexed tokenId, address indexed owner, string metadataURI);
    event AgentDeactivated(uint256 indexed tokenId);
    event AgentReactivated(uint256 indexed tokenId);

    function setUp() public {
        registry = new AgentRegistry();
    }

    // ============ 注册测试 ============

    function test_RegisterAgent() public {
        vm.startPrank(alice);

        // 预期发出事件
        vm.expectEmit(true, true, false, true);
        emit AgentRegistered(1, alice, METADATA_URI);

        uint256 tokenId = registry.registerAgent(METADATA_URI);

        vm.stopPrank();

        // 验证返回值
        assertEq(tokenId, 1, "tokenId should be 1");

        // 验证 NFT 所有权
        assertEq(registry.ownerOf(tokenId), alice, "owner should be alice");

        // 验证 Agent 信息
        IAgentRegistry.AgentInfo memory info = registry.getAgentInfo(tokenId);
        assertEq(info.owner, alice, "info.owner should be alice");
        assertEq(info.metadataURI, METADATA_URI, "metadataURI should match");
        assertTrue(info.isActive, "agent should be active");
        assertGt(info.registeredAt, 0, "registeredAt should be set");

        // 验证 tokenURI
        assertEq(registry.tokenURI(tokenId), METADATA_URI, "tokenURI should match");

        // 验证 isRegisteredAgent
        assertTrue(registry.isRegisteredAgent(tokenId), "should be registered");
    }

    function test_RegisterMultipleAgents() public {
        vm.prank(alice);
        uint256 tokenId1 = registry.registerAgent(METADATA_URI);

        vm.prank(bob);
        uint256 tokenId2 = registry.registerAgent(NEW_METADATA_URI);

        assertEq(tokenId1, 1, "first tokenId should be 1");
        assertEq(tokenId2, 2, "second tokenId should be 2");

        assertEq(registry.ownerOf(tokenId1), alice);
        assertEq(registry.ownerOf(tokenId2), bob);

        assertEq(registry.totalAgents(), 2, "total agents should be 2");
    }

    function test_RevertWhen_RegisterWithEmptyURI() public {
        vm.prank(alice);
        vm.expectRevert(AgentRegistry.EmptyMetadataURI.selector);
        registry.registerAgent("");
    }

    // ============ 停用/激活测试 ============

    function test_DeactivateAgent() public {
        vm.startPrank(alice);
        uint256 tokenId = registry.registerAgent(METADATA_URI);

        vm.expectEmit(true, false, false, false);
        emit AgentDeactivated(tokenId);

        registry.deactivateAgent(tokenId);
        vm.stopPrank();

        // 验证状态
        IAgentRegistry.AgentInfo memory info = registry.getAgentInfo(tokenId);
        assertFalse(info.isActive, "agent should be deactivated");
        assertFalse(registry.isRegisteredAgent(tokenId), "should not be registered");
    }

    function test_ReactivateAgent() public {
        vm.startPrank(alice);
        uint256 tokenId = registry.registerAgent(METADATA_URI);
        registry.deactivateAgent(tokenId);

        vm.expectEmit(true, false, false, false);
        emit AgentReactivated(tokenId);

        registry.reactivateAgent(tokenId);
        vm.stopPrank();

        // 验证状态
        IAgentRegistry.AgentInfo memory info = registry.getAgentInfo(tokenId);
        assertTrue(info.isActive, "agent should be active");
        assertTrue(registry.isRegisteredAgent(tokenId), "should be registered");
    }

    function test_RevertWhen_DeactivateNotOwner() public {
        vm.prank(alice);
        uint256 tokenId = registry.registerAgent(METADATA_URI);

        vm.prank(bob);
        vm.expectRevert(AgentRegistry.OnlyAgentOwner.selector);
        registry.deactivateAgent(tokenId);
    }

    function test_RevertWhen_DeactivateAlreadyDeactivated() public {
        vm.startPrank(alice);
        uint256 tokenId = registry.registerAgent(METADATA_URI);
        registry.deactivateAgent(tokenId);

        vm.expectRevert(AgentRegistry.AgentAlreadyDeactivated.selector);
        registry.deactivateAgent(tokenId);
        vm.stopPrank();
    }

    function test_RevertWhen_ReactivateAlreadyActive() public {
        vm.startPrank(alice);
        uint256 tokenId = registry.registerAgent(METADATA_URI);

        vm.expectRevert(AgentRegistry.AgentAlreadyActive.selector);
        registry.reactivateAgent(tokenId);
        vm.stopPrank();
    }

    // ============ 元数据更新测试 ============

    function test_UpdateMetadataURI() public {
        vm.startPrank(alice);
        uint256 tokenId = registry.registerAgent(METADATA_URI);

        registry.updateMetadataURI(tokenId, NEW_METADATA_URI);
        vm.stopPrank();

        assertEq(registry.tokenURI(tokenId), NEW_METADATA_URI);

        IAgentRegistry.AgentInfo memory info = registry.getAgentInfo(tokenId);
        assertEq(info.metadataURI, NEW_METADATA_URI);
    }

    function test_RevertWhen_UpdateMetadataNotOwner() public {
        vm.prank(alice);
        uint256 tokenId = registry.registerAgent(METADATA_URI);

        vm.prank(bob);
        vm.expectRevert(AgentRegistry.OnlyAgentOwner.selector);
        registry.updateMetadataURI(tokenId, NEW_METADATA_URI);
    }

    function test_RevertWhen_UpdateMetadataEmptyURI() public {
        vm.startPrank(alice);
        uint256 tokenId = registry.registerAgent(METADATA_URI);

        vm.expectRevert(AgentRegistry.EmptyMetadataURI.selector);
        registry.updateMetadataURI(tokenId, "");
        vm.stopPrank();
    }

    // ============ 转让测试 ============

    function test_TransferUpdatesOwner() public {
        vm.prank(alice);
        uint256 tokenId = registry.registerAgent(METADATA_URI);

        vm.prank(alice);
        registry.transferFrom(alice, bob, tokenId);

        // 验证 NFT 所有权已转移
        assertEq(registry.ownerOf(tokenId), bob);

        // 验证 AgentInfo 中的 owner 也已更新
        IAgentRegistry.AgentInfo memory info = registry.getAgentInfo(tokenId);
        assertEq(info.owner, bob);

        // 验证新 owner 可以操作
        vm.prank(bob);
        registry.deactivateAgent(tokenId);

        info = registry.getAgentInfo(tokenId);
        assertFalse(info.isActive);
    }

    // ============ 查询测试 ============

    function test_GetAgentInfo_RevertForNonExistent() public {
        vm.expectRevert(AgentRegistry.AgentNotExists.selector);
        registry.getAgentInfo(999);
    }

    function test_IsRegisteredAgent_ReturnsFalseForNonExistent() public view {
        assertFalse(registry.isRegisteredAgent(0));
        assertFalse(registry.isRegisteredAgent(999));
    }

    function test_TotalAgents() public {
        assertEq(registry.totalAgents(), 0);

        vm.prank(alice);
        registry.registerAgent(METADATA_URI);

        assertEq(registry.totalAgents(), 1);

        vm.prank(bob);
        registry.registerAgent(METADATA_URI);

        assertEq(registry.totalAgents(), 2);
    }

    // ============ 模糊测试 ============

    function testFuzz_RegisterAgent(string memory uri) public {
        vm.assume(bytes(uri).length > 0);

        vm.prank(alice);
        uint256 tokenId = registry.registerAgent(uri);

        assertEq(registry.ownerOf(tokenId), alice);
        assertEq(registry.tokenURI(tokenId), uri);
    }
}
