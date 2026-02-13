'use client';

import { useMemo } from 'react';
import { useAccount, usePublicClient, useWalletClient, useChainId } from 'wagmi';
import {
  createPublicClient,
  createWalletClient,
  http,
  PublicClient,
  WalletClient,
  Chain,
  encodeFunctionData,
  decodeEventLog,
  parseUnits,
  formatUnits,
} from 'viem';
import { base, bsc } from 'viem/chains';
import { CONTRACT_ADDRESSES } from '@/config/wagmi';

// 从 SDK 导入 ABI（简化版，直接在这里定义避免依赖问题）
const AGENT_REGISTRY_ABI = [
  {
    name: 'registerAgent',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [{ name: 'metadataURI', type: 'string' }],
    outputs: [{ name: 'tokenId', type: 'uint256' }],
  },
  {
    name: 'AgentRegistered',
    type: 'event',
    inputs: [
      { name: 'tokenId', type: 'uint256', indexed: true },
      { name: 'owner', type: 'address', indexed: true },
      { name: 'metadataURI', type: 'string', indexed: false },
    ],
  },
] as const;

const AGENT_ACCOUNT_FACTORY_ABI = [
  {
    name: 'createAccount',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: '_owner', type: 'address' },
      { name: '_agent', type: 'address' },
      { name: '_agentTokenId', type: 'uint256' },
      { name: '_perTxLimit', type: 'uint256' },
      { name: '_dailyLimit', type: 'uint256' },
      { name: '_tokenWhitelist', type: 'address[]' },
      { name: '_additionalAgents', type: 'address[]' },
    ],
    outputs: [{ name: 'account', type: 'address' }],
  },
  {
    name: 'getAccountByAgent',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: '_agentTokenId', type: 'uint256' }],
    outputs: [{ name: '', type: 'address' }],
  },
  {
    name: 'AccountCreated',
    type: 'event',
    inputs: [
      { name: 'account', type: 'address', indexed: true },
      { name: 'owner', type: 'address', indexed: true },
      { name: 'agentTokenId', type: 'uint256', indexed: true },
    ],
  },
] as const;

const AGENT_ACCOUNT_ABI = [
  {
    name: 'execute',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: 'target', type: 'address' },
      { name: 'value', type: 'uint256' },
      { name: 'data', type: 'bytes' },
    ],
    outputs: [{ name: '', type: 'bytes' }],
  },
] as const;

const ERC20_ABI = [
  {
    name: 'approve',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: 'spender', type: 'address' },
      { name: 'amount', type: 'uint256' },
    ],
    outputs: [{ name: '', type: 'bool' }],
  },
  {
    name: 'balanceOf',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'account', type: 'address' }],
    outputs: [{ name: '', type: 'uint256' }],
  },
] as const;

const SWAP_ROUTER_ABI = [
  {
    name: 'swap',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      {
        name: 'params',
        type: 'tuple',
        components: [
          { name: 'agentAccount', type: 'address' },
          { name: 'agentTokenId', type: 'uint256' },
          { name: 'tokenIn', type: 'address' },
          { name: 'tokenOut', type: 'address' },
          { name: 'amountIn', type: 'uint256' },
          { name: 'minAmountOut', type: 'uint256' },
          { name: 'routerType', type: 'uint8' },
          { name: 'feeTier', type: 'uint24' },
          { name: 'routerData', type: 'bytes' },
        ],
      },
    ],
    outputs: [{ name: 'amountOut', type: 'uint256' }],
  },
  {
    name: 'SwapExecuted',
    type: 'event',
    inputs: [
      { name: 'agentTokenId', type: 'uint256', indexed: true },
      { name: 'tokenIn', type: 'address', indexed: true },
      { name: 'tokenOut', type: 'address', indexed: true },
      { name: 'amountIn', type: 'uint256', indexed: false },
      { name: 'amountOut', type: 'uint256', indexed: false },
      { name: 'routerType', type: 'uint8', indexed: false },
      { name: 'fee', type: 'uint256', indexed: false },
    ],
  },
] as const;

const STRATEGY_ENGINE_ABI = [
  {
    name: 'createStrategy',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: 'strategyType', type: 'uint8' },
      { name: 'agentAccountAddress', type: 'address' },
      { name: 'agentTokenId', type: 'uint256' },
      { name: 'tokenIn', type: 'address' },
      { name: 'tokenOut', type: 'address' },
      { name: 'amountIn', type: 'uint256' },
      { name: 'targetPrice', type: 'uint256' },
      { name: 'interval', type: 'uint256' },
      { name: 'maxExecutions', type: 'uint256' },
      { name: 'slippageBps', type: 'uint256' },
    ],
    outputs: [{ name: 'strategyId', type: 'uint256' }],
  },
  {
    name: 'StrategyCreated',
    type: 'event',
    inputs: [
      { name: 'strategyId', type: 'uint256', indexed: true },
      { name: 'agentAccount', type: 'address', indexed: true },
      { name: 'strategyType', type: 'uint8', indexed: false },
    ],
  },
] as const;

// 策略类型映射
const STRATEGY_TYPE_MAP: Record<string, number> = {
  LIMIT_ORDER: 0,
  DCA: 1,
  TAKE_PROFIT: 2,
  STOP_LOSS: 3,
};

export function useAgentSwap() {
  const { address } = useAccount();
  const chainId = useChainId();
  const publicClient = usePublicClient();
  const { data: walletClient } = useWalletClient();

  // 根据连接的链选择合约地址，默认 Base 主网
  const networkKey = chainId === bsc.id ? 'bsc' : 'base';
  const addresses = CONTRACT_ADDRESSES[networkKey];

  const sdk = useMemo(() => {
    if (!walletClient || !publicClient || !address) return null;

    return {
      // 注册 Agent
      async registerAgent(metadataURI: string) {
        const hash = await walletClient.writeContract({
          address: addresses.AgentRegistry,
          abi: AGENT_REGISTRY_ABI,
          functionName: 'registerAgent',
          args: [metadataURI],
        });

        const receipt = await publicClient.waitForTransactionReceipt({ hash });

        // 从事件中提取 tokenId
        let tokenId = BigInt(0);
        for (const log of receipt.logs) {
          try {
            const event = decodeEventLog({
              abi: AGENT_REGISTRY_ABI,
              data: log.data,
              topics: log.topics,
            });
            if (event.eventName === 'AgentRegistered') {
              tokenId = (event.args as { tokenId: bigint }).tokenId;
              break;
            }
          } catch {}
        }

        return { tokenId, txHash: hash };
      },

      // 创建 AgentAccount
      async createAccount(params: {
        agentAddress: `0x${string}`;
        agentTokenId: bigint;
        perTxLimitUSD?: bigint;
        dailyLimitUSD?: bigint;
        allowedTokens?: `0x${string}`[];
      }) {
        const perTxLimit = params.perTxLimitUSD ?? BigInt(1000) * BigInt(10 ** 8);
        const dailyLimit = params.dailyLimitUSD ?? BigInt(10000) * BigInt(10 ** 8);
        const tokenWhitelist = params.allowedTokens ?? [];
        const additionalAgents = [addresses.StrategyEngine];

        const hash = await walletClient.writeContract({
          address: addresses.AgentAccountFactory,
          abi: AGENT_ACCOUNT_FACTORY_ABI,
          functionName: 'createAccount',
          args: [
            address,
            params.agentAddress,
            params.agentTokenId,
            perTxLimit,
            dailyLimit,
            tokenWhitelist,
            additionalAgents,
          ],
        });

        const receipt = await publicClient.waitForTransactionReceipt({ hash });

        // 从事件中提取账户地址
        let accountAddress = '0x0' as `0x${string}`;
        for (const log of receipt.logs) {
          try {
            const event = decodeEventLog({
              abi: AGENT_ACCOUNT_FACTORY_ABI,
              data: log.data,
              topics: log.topics,
            });
            if (event.eventName === 'AccountCreated') {
              accountAddress = (event.args as { account: `0x${string}` }).account;
              break;
            }
          } catch {}
        }

        return { accountAddress, txHash: hash };
      },

      // 获取 Agent 对应的账户地址
      async getAccountByAgent(tokenId: bigint) {
        return publicClient.readContract({
          address: addresses.AgentAccountFactory,
          abi: AGENT_ACCOUNT_FACTORY_ABI,
          functionName: 'getAccountByAgent',
          args: [tokenId],
        }) as Promise<`0x${string}`>;
      },

      // 执行 Swap
      async swap(params: {
        agentAccount: `0x${string}`;
        agentTokenId: bigint;
        tokenIn: `0x${string}`;
        tokenOut: `0x${string}`;
        amountIn: bigint;
        minAmountOut?: bigint;
        slippageBps?: number;
      }) {
        // Step 1: 通过 AgentAccount.execute() 授权 tokenIn 给 SwapRouter
        const approveData = encodeFunctionData({
          abi: ERC20_ABI,
          functionName: 'approve',
          args: [addresses.SwapRouter, params.amountIn],
        });

        await walletClient.writeContract({
          address: params.agentAccount,
          abi: AGENT_ACCOUNT_ABI,
          functionName: 'execute',
          args: [params.tokenIn, BigInt(0), approveData],
        });

        // Step 2: 通过 AgentAccount.execute() 间接调用 SwapRouter.swap()
        // 这样 msg.sender 是 AgentAccount 地址，可以通过 onlyAuthorized 检查
        const swapParams = {
          agentAccount: params.agentAccount,
          agentTokenId: params.agentTokenId,
          tokenIn: params.tokenIn,
          tokenOut: params.tokenOut,
          amountIn: params.amountIn,
          minAmountOut: params.minAmountOut ?? BigInt(0),
          routerType: 0, // Auto
          feeTier: 0,
          routerData: '0x' as `0x${string}`,
        };

        // 编码 swap calldata
        const swapCalldata = encodeFunctionData({
          abi: SWAP_ROUTER_ABI,
          functionName: 'swap',
          args: [swapParams],
        });

        // 通过 AgentAccount.execute() 调用 SwapRouter.swap()
        const hash = await walletClient.writeContract({
          address: params.agentAccount,
          abi: AGENT_ACCOUNT_ABI,
          functionName: 'execute',
          args: [addresses.SwapRouter, BigInt(0), swapCalldata],
        });

        const receipt = await publicClient.waitForTransactionReceipt({ hash });

        // 从 SwapExecuted 事件中解析 amountOut
        let amountOut = BigInt(0);
        for (const log of receipt.logs) {
          try {
            const event = decodeEventLog({
              abi: SWAP_ROUTER_ABI,
              data: log.data,
              topics: log.topics,
            });
            if (event.eventName === 'SwapExecuted') {
              amountOut = (event.args as { amountOut: bigint }).amountOut;
              break;
            }
          } catch {}
        }

        return { amountOut, txHash: hash };
      },

      // 创建策略
      async createStrategy(params: {
        type: 'LIMIT_ORDER' | 'DCA' | 'TAKE_PROFIT' | 'STOP_LOSS';
        agentAccount: `0x${string}`;
        agentTokenId: bigint;
        tokenIn: `0x${string}`;
        tokenOut: `0x${string}`;
        amountIn: bigint;
        targetPrice?: bigint;
        interval?: number;
        maxExecutions?: number;
        slippageBps?: number;
      }) {
        const strategyType = STRATEGY_TYPE_MAP[params.type];

        const hash = await walletClient.writeContract({
          address: addresses.StrategyEngine,
          abi: STRATEGY_ENGINE_ABI,
          functionName: 'createStrategy',
          args: [
            strategyType,
            params.agentAccount,
            params.agentTokenId,
            params.tokenIn,
            params.tokenOut,
            params.amountIn,
            params.targetPrice ?? BigInt(0),
            BigInt(params.interval ?? 0),
            BigInt(params.maxExecutions ?? 0),
            BigInt(params.slippageBps ?? 50),
          ],
        });

        const receipt = await publicClient.waitForTransactionReceipt({ hash });

        // 从事件中提取 strategyId
        let strategyId = BigInt(0);
        for (const log of receipt.logs) {
          try {
            const event = decodeEventLog({
              abi: STRATEGY_ENGINE_ABI,
              data: log.data,
              topics: log.topics,
            });
            if (event.eventName === 'StrategyCreated') {
              strategyId = (event.args as { strategyId: bigint }).strategyId;
              break;
            }
          } catch {}
        }

        return { strategyId, txHash: hash };
      },

      // 获取 Token 余额
      async getTokenBalance(token: `0x${string}`, account: `0x${string}`) {
        return publicClient.readContract({
          address: token,
          abi: ERC20_ABI,
          functionName: 'balanceOf',
          args: [account],
        }) as Promise<bigint>;
      },
    };
  }, [walletClient, publicClient, address, addresses, chainId]);

  return sdk;
}

// 导出工具函数
export { parseUnits, formatUnits };
