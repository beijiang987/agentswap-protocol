import { BigInt, Bytes } from '@graphprotocol/graph-ts';
import {
  AgentRegistered,
  AgentDeactivated,
  MetadataUpdated,
} from '../../generated/AgentRegistry/AgentRegistry';
import { Agent, ProtocolStats, DailyStats } from '../../generated/schema';
import { getOrCreateProtocolStats, getOrCreateDailyStats, getDayId } from './helpers';

/**
 * 处理 Agent 注册事件
 */
export function handleAgentRegistered(event: AgentRegistered): void {
  let tokenId = event.params.tokenId.toString();

  // 创建 Agent 实体
  let agent = new Agent(tokenId);
  agent.owner = event.params.owner;
  agent.metadataURI = event.params.metadataURI;
  agent.registeredAt = event.block.timestamp;
  agent.isActive = true;
  agent.save();

  // 更新协议统计
  let stats = getOrCreateProtocolStats();
  stats.totalAgents = stats.totalAgents.plus(BigInt.fromI32(1));
  stats.activeAgents = stats.activeAgents.plus(BigInt.fromI32(1));
  stats.save();

  // 更新每日统计
  let dayId = getDayId(event.block.timestamp);
  let dailyStats = getOrCreateDailyStats(dayId, event.block.timestamp);
  dailyStats.newAgents = dailyStats.newAgents.plus(BigInt.fromI32(1));
  dailyStats.save();
}

/**
 * 处理 Agent 停用事件
 */
export function handleAgentDeactivated(event: AgentDeactivated): void {
  let tokenId = event.params.tokenId.toString();
  let agent = Agent.load(tokenId);

  if (agent) {
    agent.isActive = false;
    agent.save();

    // 更新协议统计
    let stats = getOrCreateProtocolStats();
    stats.activeAgents = stats.activeAgents.minus(BigInt.fromI32(1));
    stats.save();
  }
}

/**
 * 处理元数据更新事件
 */
export function handleMetadataUpdated(event: MetadataUpdated): void {
  let tokenId = event.params.tokenId.toString();
  let agent = Agent.load(tokenId);

  if (agent) {
    agent.metadataURI = event.params.metadataURI;
    agent.save();
  }
}
