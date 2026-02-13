import {
  createPublicClient,
  createWalletClient,
  http,
  getContract,
  PublicClient,
  WalletClient,
  Chain,
} from 'viem';
import { privateKeyToAccount } from 'viem/accounts';
import { ChainConfig } from './config.js';

/**
 * StrategyEngine ABI（仅包含 Keeper 需要的函数）
 */
export const strategyEngineAbi = [
  {
    name: 'checkUpkeep',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'strategyId', type: 'uint256' }],
    outputs: [
      { name: 'canExecute', type: 'bool' },
      { name: 'reason', type: 'bytes' },
    ],
  },
  {
    name: 'executeStrategy',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [{ name: 'strategyId', type: 'uint256' }],
    outputs: [],
  },
  {
    name: 'performUpkeep',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [{ name: 'strategyId', type: 'uint256' }],
    outputs: [],
  },
  {
    name: 'getStrategy',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'strategyId', type: 'uint256' }],
    outputs: [
      {
        name: '',
        type: 'tuple',
        components: [
          { name: 'strategyType', type: 'uint8' },
          { name: 'agentAccountAddress', type: 'address' },
          { name: 'agentTokenId', type: 'uint256' },
          { name: 'tokenIn', type: 'address' },
          { name: 'tokenOut', type: 'address' },
          { name: 'amountIn', type: 'uint256' },
          { name: 'targetPrice', type: 'uint256' },
          { name: 'interval', type: 'uint256' },
          { name: 'lastExecuted', type: 'uint256' },
          { name: 'maxExecutions', type: 'uint256' },
          { name: 'executionCount', type: 'uint256' },
          { name: 'slippageBps', type: 'uint256' },
          { name: 'isActive', type: 'bool' },
          { name: 'creator', type: 'address' },
        ],
      },
    ],
  },
  {
    name: 'StrategyCreated',
    type: 'event',
    inputs: [
      { name: 'strategyId', type: 'uint256', indexed: true },
      { name: 'creator', type: 'address', indexed: true },
      { name: 'strategyType', type: 'uint8', indexed: false },
      { name: 'agentAccountAddress', type: 'address', indexed: false },
    ],
  },
  {
    name: 'StrategyCancelled',
    type: 'event',
    inputs: [{ name: 'strategyId', type: 'uint256', indexed: true }],
  },
  {
    name: 'StrategyExecuted',
    type: 'event',
    inputs: [
      { name: 'strategyId', type: 'uint256', indexed: true },
      { name: 'amountIn', type: 'uint256', indexed: false },
      { name: 'amountOut', type: 'uint256', indexed: false },
      { name: 'executionCount', type: 'uint256', indexed: false },
    ],
  },
] as const;

/**
 * 合约实例
 */
export interface Contracts {
  publicClient: PublicClient;
  walletClient: WalletClient;
  strategyEngine: ReturnType<typeof getContract>;
  strategyEngineAddress: `0x${string}`;
  chain: Chain;
}

/**
 * 创建合约实例
 */
export function createContracts(config: ChainConfig): Contracts {
  const account = privateKeyToAccount(config.privateKey);

  const publicClient = createPublicClient({
    chain: config.chain,
    transport: http(config.rpcUrl),
  });

  const walletClient = createWalletClient({
    account,
    chain: config.chain,
    transport: http(config.rpcUrl),
  });

  const strategyEngine = getContract({
    address: config.strategyEngine,
    abi: strategyEngineAbi,
    client: { public: publicClient, wallet: walletClient },
  });

  return {
    publicClient,
    walletClient,
    strategyEngine,
    strategyEngineAddress: config.strategyEngine,
    chain: config.chain,
  };
}
