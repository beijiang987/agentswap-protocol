// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "./interfaces/IAgentRank.sol";

/**
 * @title AgentRank
 * @notice AI Agent 信誉系统
 * @dev 记录交易结果、计算信誉分、防止 Sybil 攻击
 */
contract AgentRank is IAgentRank, AccessControl {
    // ============ 常量 ============

    /// @notice SwapRouter 角色标识
    bytes32 public constant ROUTER_ROLE = keccak256("ROUTER_ROLE");

    /// @notice 最低交易次数要求（显示信誉分）
    uint256 public constant MIN_TRADES_FOR_REPUTATION = 5;

    /// @notice 成功率权重（60%）
    uint256 public constant SUCCESS_RATE_WEIGHT = 60;

    /// @notice 评分权重（40%）
    uint256 public constant REVIEW_SCORE_WEIGHT = 40;

    // ============ 状态变量 ============

    /// @notice agentTokenId => ReputationData 映射
    mapping(uint256 => ReputationData) private _reputationData;

    /// @notice agentTokenId => 交易对手方列表映射
    mapping(uint256 => mapping(address => bool)) private _tradedWith;

    /// @notice agentTokenId => 评价者 => 是否已评价
    mapping(uint256 => mapping(address => bool)) private _hasReviewed;

    /// @notice agentTokenId => 评价列表
    mapping(uint256 => Review[]) private _reviews;

    // ============ 错误定义 ============

    error InvalidScore();
    error NotTradedWith();
    error AlreadyReviewed();
    error ZeroAddress();

    // ============ 构造函数 ============

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }

    // ============ Router 函数（仅 SwapRouter 可调用） ============

    /**
     * @notice 记录交易结果
     * @param agentTokenId Agent 的 tokenId
     * @param counterparty 交易对手方
     * @param success 交易是否成功
     * @dev 只有 SwapRouter 可以调用此函数
     */
    function recordTrade(
        uint256 agentTokenId,
        address counterparty,
        bool success
    ) external override onlyRole(ROUTER_ROLE) {
        if (counterparty == address(0)) revert ZeroAddress();

        ReputationData storage data = _reputationData[agentTokenId];

        data.totalTrades++;
        if (success) {
            data.successfulTrades++;
        }
        data.lastUpdated = block.timestamp;

        // 记录交易对手方（用于验证评价资格）
        _tradedWith[agentTokenId][counterparty] = true;

        emit TradeRecorded(agentTokenId, success, data.totalTrades);

        // 如果达到最低交易次数，发出信誉更新事件
        if (data.totalTrades == MIN_TRADES_FOR_REPUTATION) {
            emit ReputationUpdated(agentTokenId, _calculateReputation(agentTokenId));
        }
    }

    // ============ 评价函数 ============

    /**
     * @notice 提交评价
     * @param agentTokenId Agent 的 tokenId
     * @param score 评分 (1-100)
     * @param comment 评论
     * @dev 只有与该 Agent 交易过的用户可以评价，且每人只能评价一次
     */
    function submitReview(
        uint256 agentTokenId,
        uint8 score,
        string calldata comment
    ) external override {
        // 验证评分范围
        if (score < 1 || score > 100) revert InvalidScore();

        // 验证是否有交易记录
        if (!_tradedWith[agentTokenId][msg.sender]) revert NotTradedWith();

        // 验证是否已评价
        if (_hasReviewed[agentTokenId][msg.sender]) revert AlreadyReviewed();

        // 标记为已评价
        _hasReviewed[agentTokenId][msg.sender] = true;

        // 更新信誉数据
        ReputationData storage data = _reputationData[agentTokenId];
        data.totalScore += score;
        data.reviewCount++;
        data.lastUpdated = block.timestamp;

        // 记录评价
        _reviews[agentTokenId].push(Review({
            reviewer: msg.sender,
            score: score,
            comment: comment,
            timestamp: block.timestamp
        }));

        emit ReviewSubmitted(agentTokenId, msg.sender, score, comment);
        emit ReputationUpdated(agentTokenId, _calculateReputation(agentTokenId));
    }

    // ============ 查询函数 ============

    /**
     * @notice 获取信誉分
     * @param agentTokenId Agent 的 tokenId
     * @return 综合信誉分 (0-100)
     * @dev 公式：(成功率 * 60 + 平均评分 * 40) / 100
     *      如果交易次数不足，返回 0
     */
    function getReputation(uint256 agentTokenId) external view override returns (uint256) {
        ReputationData storage data = _reputationData[agentTokenId];

        // 交易次数不足，返回 0
        if (data.totalTrades < MIN_TRADES_FOR_REPUTATION) {
            return 0;
        }

        return _calculateReputation(agentTokenId);
    }

    /**
     * @notice 获取信誉数据
     */
    function getReputationData(uint256 agentTokenId)
        external
        view
        override
        returns (ReputationData memory)
    {
        return _reputationData[agentTokenId];
    }

    /**
     * @notice 检查是否满足最低交易次数
     */
    function hasEnoughTrades(uint256 agentTokenId) external view override returns (bool) {
        return _reputationData[agentTokenId].totalTrades >= MIN_TRADES_FOR_REPUTATION;
    }

    /**
     * @notice 检查是否已评价
     */
    function hasReviewed(uint256 agentTokenId, address reviewer)
        external
        view
        override
        returns (bool)
    {
        return _hasReviewed[agentTokenId][reviewer];
    }

    /**
     * @notice 检查是否有过交易
     */
    function hasTradedWith(uint256 agentTokenId, address user)
        external
        view
        override
        returns (bool)
    {
        return _tradedWith[agentTokenId][user];
    }

    /**
     * @notice 获取 Agent 的所有评价
     * @param agentTokenId Agent 的 tokenId
     * @return 评价数组
     */
    function getReviews(uint256 agentTokenId) external view returns (Review[] memory) {
        return _reviews[agentTokenId];
    }

    /**
     * @notice 获取 Agent 的评价数量
     */
    function getReviewCount(uint256 agentTokenId) external view returns (uint256) {
        return _reviews[agentTokenId].length;
    }

    // ============ 内部函数 ============

    /**
     * @notice 计算信誉分
     * @dev 公式：(成功率 * 60 + 平均评分 * 40) / 100
     */
    function _calculateReputation(uint256 agentTokenId) internal view returns (uint256) {
        ReputationData storage data = _reputationData[agentTokenId];

        // 计算成功率 (0-100)
        uint256 successRate = 0;
        if (data.totalTrades > 0) {
            successRate = (data.successfulTrades * 100) / data.totalTrades;
        }

        // 计算平均评分 (0-100)
        uint256 avgScore = 0;
        if (data.reviewCount > 0) {
            avgScore = data.totalScore / data.reviewCount;
        } else {
            // 没有评分时，默认使用 50 分
            avgScore = 50;
        }

        // 加权计算
        uint256 reputation = (successRate * SUCCESS_RATE_WEIGHT + avgScore * REVIEW_SCORE_WEIGHT) / 100;

        // 确保范围在 0-100
        if (reputation > 100) {
            reputation = 100;
        }

        return reputation;
    }

    // ============ 管理函数 ============

    /**
     * @notice 授予 Router 角色
     * @param router SwapRouter 地址
     */
    function grantRouterRole(address router) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _grantRole(ROUTER_ROLE, router);
    }

    /**
     * @notice 撤销 Router 角色
     * @param router SwapRouter 地址
     */
    function revokeRouterRole(address router) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _revokeRole(ROUTER_ROLE, router);
    }
}
