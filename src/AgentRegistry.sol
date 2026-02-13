// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "./interfaces/IAgentRegistry.sol";

/**
 * @title AgentRegistry
 * @notice AI Agent 身份注册合约
 * @dev 基于 ERC-721，每个 Agent 注册时铸造一个身份 NFT
 *      实现 ERC-8004 身份验证标准
 */
contract AgentRegistry is ERC721URIStorage, Ownable, IAgentRegistry {
    // ============ 状态变量 ============

    /// @notice 下一个要铸造的 tokenId
    uint256 private _nextTokenId;

    /// @notice tokenId => AgentInfo 映射
    mapping(uint256 => AgentInfo) private _agentInfos;

    // ============ 错误定义 ============

    /// @notice 只有 Agent 拥有者可以调用
    error OnlyAgentOwner();

    /// @notice Agent 不存在
    error AgentNotExists();

    /// @notice Agent 已停用
    error AgentAlreadyDeactivated();

    /// @notice Agent 已激活
    error AgentAlreadyActive();

    /// @notice 元数据 URI 不能为空
    error EmptyMetadataURI();

    // ============ 修饰符 ============

    /// @notice 只有 Agent 拥有者可以调用
    modifier onlyAgentOwner(uint256 tokenId) {
        if (ownerOf(tokenId) != msg.sender) {
            revert OnlyAgentOwner();
        }
        _;
    }

    // ============ 构造函数 ============

    constructor() ERC721("AgentSwap Agent", "AGENT") Ownable(msg.sender) {
        _nextTokenId = 1; // tokenId 从 1 开始
    }

    // ============ 外部函数 ============

    /**
     * @notice 注册新的 AI Agent
     * @param metadataURI 元数据 URI（指向链下 JSON，包含 agent 信息）
     * @return tokenId 返回新铸造的 NFT ID
     * @dev 任何人都可以注册 Agent
     */
    function registerAgent(string memory metadataURI) external override returns (uint256 tokenId) {
        if (bytes(metadataURI).length == 0) {
            revert EmptyMetadataURI();
        }

        tokenId = _nextTokenId++;

        // 铸造 NFT 给调用者
        _safeMint(msg.sender, tokenId);

        // 设置 token URI
        _setTokenURI(tokenId, metadataURI);

        // 记录 Agent 信息
        _agentInfos[tokenId] = AgentInfo({
            owner: msg.sender,
            metadataURI: metadataURI,
            registeredAt: block.timestamp,
            isActive: true
        });

        emit AgentRegistered(tokenId, msg.sender, metadataURI);
    }

    /**
     * @notice 停用 Agent
     * @param tokenId Agent 的 NFT ID
     * @dev 只有 Agent 拥有者可以停用
     */
    function deactivateAgent(uint256 tokenId) external override onlyAgentOwner(tokenId) {
        if (!_agentInfos[tokenId].isActive) {
            revert AgentAlreadyDeactivated();
        }

        _agentInfos[tokenId].isActive = false;

        emit AgentDeactivated(tokenId);
    }

    /**
     * @notice 重新激活 Agent
     * @param tokenId Agent 的 NFT ID
     * @dev 只有 Agent 拥有者可以重新激活
     */
    function reactivateAgent(uint256 tokenId) external override onlyAgentOwner(tokenId) {
        if (_agentInfos[tokenId].isActive) {
            revert AgentAlreadyActive();
        }

        _agentInfos[tokenId].isActive = true;

        emit AgentReactivated(tokenId);
    }

    /**
     * @notice 检查是否是已注册且激活的 Agent
     * @param tokenId Agent 的 NFT ID
     * @return 是否是有效的激活 Agent
     * @dev 使用内部 _ownerOf 函数检查，避免外部调用节省 gas
     */
    function isRegisteredAgent(uint256 tokenId) external view override returns (bool) {
        // 检查 token 是否存在
        if (tokenId == 0 || tokenId >= _nextTokenId) {
            return false;
        }

        // 使用 _ownerOf 检查 token 是否存在（未被烧毁）
        // _ownerOf 返回 address(0) 如果 token 不存在或被烧毁
        if (_ownerOf(tokenId) == address(0)) {
            return false;
        }

        return _agentInfos[tokenId].isActive;
    }

    /**
     * @notice 获取 Agent 信息
     * @param tokenId Agent 的 NFT ID
     * @return Agent 信息结构体
     */
    function getAgentInfo(uint256 tokenId) external view override returns (AgentInfo memory) {
        if (tokenId == 0 || tokenId >= _nextTokenId) {
            revert AgentNotExists();
        }

        AgentInfo memory info = _agentInfos[tokenId];
        // 更新 owner 为当前所有者（可能已转让）
        info.owner = ownerOf(tokenId);
        return info;
    }

    /**
     * @notice 更新 Agent 元数据 URI
     * @param tokenId Agent 的 NFT ID
     * @param newMetadataURI 新的元数据 URI
     * @dev 只有 Agent 拥有者可以更新
     */
    function updateMetadataURI(uint256 tokenId, string memory newMetadataURI)
        external
        override
        onlyAgentOwner(tokenId)
    {
        if (bytes(newMetadataURI).length == 0) {
            revert EmptyMetadataURI();
        }

        _setTokenURI(tokenId, newMetadataURI);
        _agentInfos[tokenId].metadataURI = newMetadataURI;
    }

    // ============ 查询函数 ============

    /**
     * @notice 获取当前已注册的 Agent 总数
     * @return 已注册的 Agent 数量
     */
    function totalAgents() external view returns (uint256) {
        return _nextTokenId - 1;
    }

    // ============ 内部函数覆写 ============

    /**
     * @notice 覆写 _update 以同步更新 AgentInfo 中的 owner
     */
    function _update(address to, uint256 tokenId, address auth)
        internal
        override
        returns (address)
    {
        address from = super._update(to, tokenId, auth);

        // 如果不是铸造操作，更新 AgentInfo 中的 owner
        if (from != address(0)) {
            _agentInfos[tokenId].owner = to;
        }

        return from;
    }
}
