import { BigInt, Bytes, Address } from '@graphprotocol/graph-ts';
import { SwapExecuted } from '../../generated/SwapRouter/SwapRouter';
import { ERC20 } from '../../generated/SwapRouter/ERC20';
import { Agent, Swap, Token, Reputation, ProtocolStats, DailyStats } from '../../generated/schema';
import { getOrCreateProtocolStats, getOrCreateDailyStats, getDayId, getOrCreateToken } from './helpers';

/**
 * 从交易 input 解析 agentAccount 地址
 * swap 函数的参数是一个 tuple，agentAccount 是第一个字段
 * input 格式: 4 bytes selector + 32 bytes offset + tuple 数据
 * tuple 第一个字段 agentAccount 在 offset 后的前 32 bytes（右对齐的 address）
 */
function parseAgentAccountFromInput(input: Bytes): Bytes {
  // swap(SwapParams) 的 input 至少需要 4 + 32 + 32 = 68 bytes
  // 函数选择器 4 bytes + tuple offset 32 bytes + agentAccount 32 bytes
  if (input.length >= 68) {
    // agentAccount 是 tuple 的第一个字段
    // 位于 offset 36 (4 selector + 32 offset) 开始的 32 bytes 中
    // address 是右对齐的，所以取后 20 bytes (index 48-68)
    let addressBytes = new Bytes(20);
    for (let i = 0; i < 20; i++) {
      addressBytes[i] = input[48 + i];
    }
    return addressBytes;
  }
  // 解析失败返回零地址
  return Bytes.fromHexString('0x0000000000000000000000000000000000000000') as Bytes;
}

/**
 * 处理 Swap 执行事件
 */
export function handleSwapExecuted(event: SwapExecuted): void {
  let swapId = event.transaction.hash.toHexString() + '-' + event.logIndex.toString();
  let agentTokenId = event.params.agentTokenId.toString();

  // 从交易 input 解析 agentAccount
  let agentAccount = parseAgentAccountFromInput(event.transaction.input);

  // 创建 Swap 实体
  let swap = new Swap(swapId);
  swap.agentTokenId = event.params.agentTokenId;
  swap.agent = agentTokenId;
  swap.agentAccount = agentAccount;
  swap.tokenIn = event.params.tokenIn;
  swap.tokenOut = event.params.tokenOut;
  swap.amountIn = event.params.amountIn;
  swap.amountOut = event.params.amountOut;
  swap.routerType = event.params.routerType;
  swap.fee = event.params.fee;
  swap.timestamp = event.block.timestamp;
  swap.txHash = event.transaction.hash;
  swap.blockNumber = event.block.number;
  swap.save();

  // 更新代币统计
  let tokenIn = getOrCreateToken(event.params.tokenIn);
  tokenIn.totalVolume = tokenIn.totalVolume.plus(event.params.amountIn);
  tokenIn.tradeCount = tokenIn.tradeCount.plus(BigInt.fromI32(1));
  tokenIn.save();

  let tokenOut = getOrCreateToken(event.params.tokenOut);
  tokenOut.totalVolume = tokenOut.totalVolume.plus(event.params.amountOut);
  tokenOut.tradeCount = tokenOut.tradeCount.plus(BigInt.fromI32(1));
  tokenOut.save();

  // 更新协议统计
  let stats = getOrCreateProtocolStats();
  stats.totalSwaps = stats.totalSwaps.plus(BigInt.fromI32(1));
  stats.totalVolume = stats.totalVolume.plus(event.params.amountIn);
  stats.totalFees = stats.totalFees.plus(event.params.fee);
  stats.save();

  // 更新每日统计
  let dayId = getDayId(event.block.timestamp);
  let dailyStats = getOrCreateDailyStats(dayId, event.block.timestamp);
  dailyStats.swapCount = dailyStats.swapCount.plus(BigInt.fromI32(1));
  dailyStats.volume = dailyStats.volume.plus(event.params.amountIn);
  dailyStats.fees = dailyStats.fees.plus(event.params.fee);
  dailyStats.save();
}
