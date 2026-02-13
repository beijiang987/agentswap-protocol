// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IAgentRegistry
 * @notice AI Agent 身份注册接口
 * @dev 基于 ERC-721，每个 Agent 注册时铸造一个身份 NFT
 */
interface IAgentRegistry {
    /// @notice Agent 信息结构体
    struct AgentInfo {
        address owner;          // Agent 拥有者地址
        string metadataURI;     // 元数据 URI（指向链下 JSON）
        uint256 registeredAt;   // 注册时间戳
        bool isActive;          // 是否激活
    }

    /// @notice Agent 注册事件
    /// @param tokenId Agent 的 NFT ID
    /// @param owner Agent 拥有者
    /// @param metadataURI 元数据 URI
    event AgentRegistered(uint256 indexed tokenId, address indexed owner, string metadataURI);

    /// @notice Agent 停用事件
    /// @param tokenId Agent 的 NFT ID
    event AgentDeactivated(uint256 indexed tokenId);

    /// @notice Agent 重新激活事件
    /// @param tokenId Agent 的 NFT ID
    event AgentReactivated(uint256 indexed tokenId);

    /// @notice 注册新的 AI Agent
    /// @param metadataURI 元数据 URI
    /// @return tokenId 返回新铸造的 NFT ID
    function registerAgent(string memory metadataURI) external returns (uint256 tokenId);

    /// @notice 停用 Agent（只有 owner 可调用）
    /// @param tokenId Agent 的 NFT ID
    function deactivateAgent(uint256 tokenId) external;

    /// @notice 重新激活 Agent（只有 owner 可调用）
    /// @param tokenId Agent 的 NFT ID
    function reactivateAgent(uint256 tokenId) external;

    /// @notice 检查是否是已注册且激活的 Agent
    /// @param tokenId Agent 的 NFT ID
    /// @return 是否是有效的激活 Agent
    function isRegisteredAgent(uint256 tokenId) external view returns (bool);

    /// @notice 获取 Agent 信息
    /// @param tokenId Agent 的 NFT ID
    /// @return Agent 信息结构体
    function getAgentInfo(uint256 tokenId) external view returns (AgentInfo memory);

    /// @notice 更新 Agent 元数据 URI（只有 owner 可调用）
    /// @param tokenId Agent 的 NFT ID
    /// @param newMetadataURI 新的元数据 URI
    function updateMetadataURI(uint256 tokenId, string memory newMetadataURI) external;
}
