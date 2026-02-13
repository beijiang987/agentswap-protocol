import { BigInt, BigDecimal, Bytes, Address } from '@graphprotocol/graph-ts';
import { ERC20 } from '../../generated/SwapRouter/ERC20';
import { ProtocolStats, DailyStats, Token, Reputation } from '../../generated/schema';

/**
 * 获取或创建协议统计数据
 */
export function getOrCreateProtocolStats(): ProtocolStats {
  let stats = ProtocolStats.load('protocol');
  if (!stats) {
    stats = new ProtocolStats('protocol');
    stats.totalAgents = BigInt.fromI32(0);
    stats.activeAgents = BigInt.fromI32(0);
    stats.totalAccounts = BigInt.fromI32(0);
    stats.totalStrategies = BigInt.fromI32(0);
    stats.activeStrategies = BigInt.fromI32(0);
    stats.totalSwaps = BigInt.fromI32(0);
    stats.totalVolume = BigInt.fromI32(0);
    stats.totalFees = BigInt.fromI32(0);
    stats.totalReviews = BigInt.fromI32(0);
    stats.save();
  }
  return stats;
}

/**
 * 获取日期 ID (YYYY-MM-DD 格式)
 */
export function getDayId(timestamp: BigInt): string {
  let dayTimestamp = timestamp.toI32() / 86400;
  return dayTimestamp.toString();
}

/**
 * 获取日期开始时间戳
 */
export function getDayStartTimestamp(timestamp: BigInt): BigInt {
  let dayTimestamp = timestamp.toI32() / 86400;
  return BigInt.fromI32(dayTimestamp * 86400);
}

/**
 * 获取或创建每日统计数据
 */
export function getOrCreateDailyStats(dayId: string, timestamp: BigInt): DailyStats {
  let stats = DailyStats.load(dayId);
  if (!stats) {
    stats = new DailyStats(dayId);
    stats.date = getDayStartTimestamp(timestamp);
    stats.newAgents = BigInt.fromI32(0);
    stats.newAccounts = BigInt.fromI32(0);
    stats.newStrategies = BigInt.fromI32(0);
    stats.swapCount = BigInt.fromI32(0);
    stats.volume = BigInt.fromI32(0);
    stats.fees = BigInt.fromI32(0);
    stats.reviewCount = BigInt.fromI32(0);
    stats.save();
  }
  return stats;
}

/**
 * 获取或创建代币实体
 */
export function getOrCreateToken(address: Bytes): Token {
  let tokenAddress = address.toHexString();
  let token = Token.load(tokenAddress);
  if (!token) {
    token = new Token(tokenAddress);

    // 尝试从合约读取代币信息
    let erc20 = ERC20.bind(Address.fromBytes(address));

    let symbolResult = erc20.try_symbol();
    token.symbol = symbolResult.reverted ? 'UNKNOWN' : symbolResult.value;

    let nameResult = erc20.try_name();
    token.name = nameResult.reverted ? 'Unknown Token' : nameResult.value;

    let decimalsResult = erc20.try_decimals();
    token.decimals = decimalsResult.reverted ? 18 : decimalsResult.value;

    token.totalVolume = BigInt.fromI32(0);
    token.tradeCount = BigInt.fromI32(0);
    token.save();
  }
  return token;
}

/**
 * 获取或创建信誉数据
 */
export function getOrCreateReputation(agentTokenId: string): Reputation {
  let reputation = Reputation.load(agentTokenId);
  if (!reputation) {
    reputation = new Reputation(agentTokenId);
    reputation.agent = agentTokenId;
    reputation.score = 0;
    reputation.totalTrades = BigInt.fromI32(0);
    reputation.successfulTrades = BigInt.fromI32(0);
    reputation.failedTrades = BigInt.fromI32(0);
    reputation.totalVolume = BigInt.fromI32(0);
    reputation.reviewCount = BigInt.fromI32(0);
    reputation.totalReviewScore = BigInt.fromI32(0);
    reputation.averageRating = BigDecimal.fromString('0');
    reputation.lastUpdated = BigInt.fromI32(0);
    reputation.save();
  }
  return reputation;
}

/**
 * 获取策略类型名称
 */
export function getStrategyTypeName(strategyType: i32): string {
  switch (strategyType) {
    case 0:
      return 'LIMIT_ORDER';
    case 1:
      return 'DCA';
    case 2:
      return 'TAKE_PROFIT';
    case 3:
      return 'STOP_LOSS';
    default:
      return 'UNKNOWN';
  }
}
