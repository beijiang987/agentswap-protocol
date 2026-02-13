// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IAgentRank
 * @notice AI Agent 信誉系统接口
 */
interface IAgentRank {
    // ============ 结构体 ============

    /// @notice 信誉数据结构
    struct ReputationData {
        uint256 totalTrades;        // 总交易次数
        uint256 successfulTrades;   // 成功交易次数
        uint256 totalScore;         // 总评分（用于计算平均分）
        uint256 reviewCount;        // 评分次数
        uint256 lastUpdated;        // 最后更新时间
    }

    /// @notice 评价信息
    struct Review {
        address reviewer;           // 评价者
        uint8 score;                // 评分 (1-100)
        string comment;             // 评论
        uint256 timestamp;          // 评价时间
    }

    // ============ 事件 ============

    /// @notice 交易记录事件
    event TradeRecorded(uint256 indexed agentTokenId, bool success, uint256 newTotalTrades);

    /// @notice 评价提交事件
    event ReviewSubmitted(
        uint256 indexed agentTokenId,
        address indexed reviewer,
        uint8 score,
        string comment
    );

    /// @notice 信誉更新事件
    event ReputationUpdated(uint256 indexed agentTokenId, uint256 newReputation);

    // ============ 函数 ============

    /// @notice 记录交易结果（仅 SwapRouter 可调用）
    /// @param agentTokenId Agent 的 tokenId
    /// @param counterparty 交易对手方
    /// @param success 交易是否成功
    function recordTrade(uint256 agentTokenId, address counterparty, bool success) external;

    /// @notice 提交评价（只有交易过的对手方可评分）
    /// @param agentTokenId Agent 的 tokenId
    /// @param score 评分 (1-100)
    /// @param comment 评论
    function submitReview(uint256 agentTokenId, uint8 score, string calldata comment) external;

    /// @notice 获取信誉分
    /// @param agentTokenId Agent 的 tokenId
    /// @return 综合信誉分 (0-100)，交易次数不足返回 0
    function getReputation(uint256 agentTokenId) external view returns (uint256);

    /// @notice 获取信誉数据
    /// @param agentTokenId Agent 的 tokenId
    /// @return ReputationData 结构体
    function getReputationData(uint256 agentTokenId) external view returns (ReputationData memory);

    /// @notice 检查是否可以显示信誉分（需要最低交易次数）
    /// @param agentTokenId Agent 的 tokenId
    /// @return 是否满足最低交易次数要求
    function hasEnoughTrades(uint256 agentTokenId) external view returns (bool);

    /// @notice 检查用户是否已经评价过某个 Agent
    /// @param agentTokenId Agent 的 tokenId
    /// @param reviewer 评价者地址
    /// @return 是否已评价
    function hasReviewed(uint256 agentTokenId, address reviewer) external view returns (bool);

    /// @notice 检查用户是否与某个 Agent 有过交易
    /// @param agentTokenId Agent 的 tokenId
    /// @param user 用户地址
    /// @return 是否有过交易
    function hasTradedWith(uint256 agentTokenId, address user) external view returns (bool);
}
