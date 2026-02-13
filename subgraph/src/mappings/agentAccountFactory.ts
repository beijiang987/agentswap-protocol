import { BigInt, Bytes, Address } from '@graphprotocol/graph-ts';
import { AccountCreated } from '../../generated/AgentAccountFactory/AgentAccountFactory';
import { AgentAccount as AgentAccountContract } from '../../generated/AgentAccountFactory/AgentAccount';
import { Agent, AgentAccount, ProtocolStats, DailyStats } from '../../generated/schema';
import { getOrCreateProtocolStats, getOrCreateDailyStats, getDayId } from './helpers';

/**
 * 处理账户创建事件
 */
export function handleAccountCreated(event: AccountCreated): void {
  let accountAddress = event.params.account.toHexString();
  let agentTokenId = event.params.agentTokenId.toString();

  // 创建 AgentAccount 实体
  let account = new AgentAccount(accountAddress);
  account.owner = event.params.owner;
  account.agentTokenId = event.params.agentTokenId;
  account.agent = agentTokenId;
  account.createdAt = event.block.timestamp;
  account.createdTxHash = event.transaction.hash;
  account.dailyUsed = BigInt.fromI32(0);
  account.lastResetDate = BigInt.fromI32(0);

  // 从 AgentAccount 合约读取详细信息
  let contract = AgentAccountContract.bind(event.params.account);

  // 读取 primaryAgent 地址
  let primaryAgentResult = contract.try_primaryAgent();
  if (!primaryAgentResult.reverted) {
    account.agentAddress = primaryAgentResult.value;
  } else {
    // fallback: 使用 owner 地址
    account.agentAddress = event.params.owner;
  }

  // 读取单笔限额
  let perTxLimitResult = contract.try_perTxLimit();
  if (!perTxLimitResult.reverted) {
    account.singleTransactionLimit = perTxLimitResult.value;
  } else {
    account.singleTransactionLimit = BigInt.fromI32(0);
  }

  // 读取每日限额
  let dailyLimitResult = contract.try_dailyLimit();
  if (!dailyLimitResult.reverted) {
    account.dailyLimit = dailyLimitResult.value;
  } else {
    account.dailyLimit = BigInt.fromI32(0);
  }

  account.save();

  // 更新 Agent 关联
  let agent = Agent.load(agentTokenId);
  if (agent) {
    agent.account = accountAddress;
    agent.save();
  }

  // 更新协议统计
  let stats = getOrCreateProtocolStats();
  stats.totalAccounts = stats.totalAccounts.plus(BigInt.fromI32(1));
  stats.save();

  // 更新每日统计
  let dayId = getDayId(event.block.timestamp);
  let dailyStats = getOrCreateDailyStats(dayId, event.block.timestamp);
  dailyStats.newAccounts = dailyStats.newAccounts.plus(BigInt.fromI32(1));
  dailyStats.save();
}
