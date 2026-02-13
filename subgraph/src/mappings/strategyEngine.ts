import { BigInt, Bytes, Address } from '@graphprotocol/graph-ts';
import {
  StrategyCreated,
  StrategyCancelled,
  StrategyExecuted,
  StrategyEngine,
} from '../../generated/StrategyEngine/StrategyEngine';
import { Strategy, StrategyExecution, ProtocolStats, DailyStats } from '../../generated/schema';
import { getOrCreateProtocolStats, getOrCreateDailyStats, getDayId, getStrategyTypeName } from './helpers';

/**
 * 处理策略创建事件
 */
export function handleStrategyCreated(event: StrategyCreated): void {
  let strategyId = event.params.strategyId.toString();

  // 创建 Strategy 实体
  let strategy = new Strategy(strategyId);
  strategy.strategyType = event.params.strategyType;
  strategy.strategyTypeName = getStrategyTypeName(event.params.strategyType);
  strategy.agentAccount = event.params.agentAccount;
  strategy.isActive = true;
  strategy.creator = event.transaction.from;
  strategy.createdAt = event.block.timestamp;
  strategy.createdTxHash = event.transaction.hash;

  // 从合约读取完整策略数据
  let contract = StrategyEngine.bind(event.address);
  let result = contract.try_getStrategy(event.params.strategyId);

  if (!result.reverted) {
    let data = result.value;
    strategy.agentTokenId = data.agentTokenId;
    strategy.agent = data.agentTokenId.toString();
    strategy.tokenIn = data.tokenIn;
    strategy.tokenOut = data.tokenOut;
    strategy.amountIn = data.amountIn;
    strategy.targetPrice = data.targetPrice;
    strategy.interval = data.interval;
    strategy.lastExecuted = data.lastExecuted;
    strategy.maxExecutions = data.maxExecutions;
    strategy.executionCount = data.executionCount;
    strategy.slippageBps = data.slippageBps;
  } else {
    // 读取失败时使用默认值
    strategy.agentTokenId = BigInt.fromI32(0);
    strategy.agent = '0';
    strategy.tokenIn = Bytes.fromHexString('0x0000000000000000000000000000000000000000') as Bytes;
    strategy.tokenOut = Bytes.fromHexString('0x0000000000000000000000000000000000000000') as Bytes;
    strategy.amountIn = BigInt.fromI32(0);
    strategy.targetPrice = BigInt.fromI32(0);
    strategy.interval = BigInt.fromI32(0);
    strategy.lastExecuted = BigInt.fromI32(0);
    strategy.maxExecutions = BigInt.fromI32(0);
    strategy.executionCount = BigInt.fromI32(0);
    strategy.slippageBps = BigInt.fromI32(0);
  }

  strategy.save();

  // 更新协议统计
  let stats = getOrCreateProtocolStats();
  stats.totalStrategies = stats.totalStrategies.plus(BigInt.fromI32(1));
  stats.activeStrategies = stats.activeStrategies.plus(BigInt.fromI32(1));
  stats.save();

  // 更新每日统计
  let dayId = getDayId(event.block.timestamp);
  let dailyStats = getOrCreateDailyStats(dayId, event.block.timestamp);
  dailyStats.newStrategies = dailyStats.newStrategies.plus(BigInt.fromI32(1));
  dailyStats.save();
}

/**
 * 处理策略取消事件
 */
export function handleStrategyCancelled(event: StrategyCancelled): void {
  let strategyId = event.params.strategyId.toString();
  let strategy = Strategy.load(strategyId);

  if (strategy) {
    strategy.isActive = false;
    strategy.cancelledAt = event.block.timestamp;
    strategy.save();

    // 更新协议统计
    let stats = getOrCreateProtocolStats();
    stats.activeStrategies = stats.activeStrategies.minus(BigInt.fromI32(1));
    stats.save();
  }
}

/**
 * 处理策略执行事件
 */
export function handleStrategyExecuted(event: StrategyExecuted): void {
  let strategyId = event.params.strategyId.toString();
  let executionId = event.transaction.hash.toHexString() + '-' + event.logIndex.toString();

  // 创建执行记录
  let execution = new StrategyExecution(executionId);
  execution.strategy = strategyId;
  execution.executedAt = event.block.timestamp;
  execution.txHash = event.transaction.hash;
  execution.priceAtExecution = event.params.priceAtExecution;
  execution.amountOut = event.params.amountOut;
  execution.success = true;
  execution.save();

  // 更新策略
  let strategy = Strategy.load(strategyId);
  if (strategy) {
    strategy.executionCount = strategy.executionCount.plus(BigInt.fromI32(1));
    strategy.lastExecuted = event.block.timestamp;

    // 检查是否达到最大执行次数
    if (strategy.maxExecutions.gt(BigInt.fromI32(0)) &&
        strategy.executionCount.ge(strategy.maxExecutions)) {
      strategy.isActive = false;

      // 更新协议统计
      let stats = getOrCreateProtocolStats();
      stats.activeStrategies = stats.activeStrategies.minus(BigInt.fromI32(1));
      stats.save();
    }

    strategy.save();
  }
}
