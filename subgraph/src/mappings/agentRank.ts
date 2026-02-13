import { BigInt, BigDecimal } from '@graphprotocol/graph-ts';
import { TradeRecorded, ReviewSubmitted } from '../../generated/AgentRank/AgentRank';
import { Agent, Reputation, Review, ProtocolStats, DailyStats } from '../../generated/schema';
import { getOrCreateProtocolStats, getOrCreateDailyStats, getDayId, getOrCreateReputation } from './helpers';

// 常量：10 USD 的 8 位精度值
const TEN_USD: BigInt = BigInt.fromI64(10 * 100000000); // 10 * 10^8

/**
 * 处理交易记录事件
 */
export function handleTradeRecorded(event: TradeRecorded): void {
  let tokenId = event.params.tokenId.toString();

  // 获取或创建信誉数据
  let reputation = getOrCreateReputation(tokenId);
  reputation.totalTrades = reputation.totalTrades.plus(BigInt.fromI32(1));
  reputation.totalVolume = reputation.totalVolume.plus(event.params.volumeUSD);

  if (event.params.success) {
    reputation.successfulTrades = reputation.successfulTrades.plus(BigInt.fromI32(1));
  } else {
    reputation.failedTrades = reputation.failedTrades.plus(BigInt.fromI32(1));
  }

  // 重新计算信誉分
  reputation.score = calculateReputationScore(reputation);
  reputation.lastUpdated = event.block.timestamp;
  reputation.save();

  // 更新 Agent 关联
  let agent = Agent.load(tokenId);
  if (agent) {
    agent.reputation = tokenId;
    agent.save();
  }
}

/**
 * 处理评价提交事件
 */
export function handleReviewSubmitted(event: ReviewSubmitted): void {
  let reviewId = event.transaction.hash.toHexString() + '-' + event.logIndex.toString();
  let tokenId = event.params.tokenId.toString();

  // 创建评价实体
  let review = new Review(reviewId);
  review.agentTokenId = event.params.tokenId;
  review.agent = tokenId;
  review.reviewer = event.params.reviewer;
  review.score = event.params.score;
  review.comment = event.params.comment;
  review.timestamp = event.block.timestamp;
  review.txHash = event.transaction.hash;
  review.save();

  // 更新信誉数据
  let reputation = getOrCreateReputation(tokenId);
  reputation.reviewCount = reputation.reviewCount.plus(BigInt.fromI32(1));
  reputation.totalReviewScore = reputation.totalReviewScore.plus(BigInt.fromI32(event.params.score));

  // 计算平均评分
  let reviewCountDecimal = reputation.reviewCount.toBigDecimal();
  let totalScoreDecimal = reputation.totalReviewScore.toBigDecimal();
  reputation.averageRating = totalScoreDecimal.div(reviewCountDecimal);

  // 重新计算信誉分
  reputation.score = calculateReputationScore(reputation);
  reputation.lastUpdated = event.block.timestamp;
  reputation.save();

  // 更新协议统计
  let stats = getOrCreateProtocolStats();
  stats.totalReviews = stats.totalReviews.plus(BigInt.fromI32(1));
  stats.save();

  // 更新每日统计
  let dayId = getDayId(event.block.timestamp);
  let dailyStats = getOrCreateDailyStats(dayId, event.block.timestamp);
  dailyStats.reviewCount = dailyStats.reviewCount.plus(BigInt.fromI32(1));
  dailyStats.save();
}

/**
 * 计算信誉分 (0-100)
 * 公式: 30% 成功率 + 30% 交易量 + 40% 评分
 */
function calculateReputationScore(reputation: Reputation): i32 {
  let score: i32 = 0;

  // 成功率分数 (最高 30 分)
  if (reputation.totalTrades.gt(BigInt.fromI32(0))) {
    // successRate = successfulTrades * 100 / totalTrades
    let successRate = reputation.successfulTrades
      .times(BigInt.fromI32(100))
      .div(reputation.totalTrades);
    // 成功率得分 = successRate * 30 / 100
    score = score + successRate.toI32() * 30 / 100;
  }

  // 交易量分数 (最高 30 分)
  // totalVolume 是 8 位精度的 USD 值
  // 每 10 USD 得 1 分，上限 30 分
  // volumeScore = totalVolume / (10 * 10^8)
  let volumeScore = reputation.totalVolume.div(TEN_USD).toI32();
  if (volumeScore > 30) {
    volumeScore = 30;
  }
  score = score + volumeScore;

  // 评价分数 (最高 40 分)
  if (reputation.reviewCount.gt(BigInt.fromI32(0))) {
    // 平均评分 1-5，转换为 0-40 分
    // ratingScore = (avgRating - 1) * 10
    // 使用 BigInt 计算避免 BigDecimal 转换问题
    // avgRating = totalReviewScore / reviewCount (范围 1-5)
    // 转换为 0-40: (avgRating - 1) * 10 = (totalReviewScore - reviewCount) * 10 / reviewCount
    let numerator = reputation.totalReviewScore
      .minus(reputation.reviewCount)
      .times(BigInt.fromI32(10));
    let ratingScoreInt = numerator.div(reputation.reviewCount).toI32();
    if (ratingScoreInt > 40) {
      ratingScoreInt = 40;
    }
    if (ratingScoreInt < 0) {
      ratingScoreInt = 0;
    }
    score = score + ratingScoreInt;
  }

  return score;
}
