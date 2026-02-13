import { config as dotenvConfig } from 'dotenv';
import { Chain, baseSepolia, bscTestnet, base, bsc } from 'viem/chains';

// 加载环境变量
dotenvConfig();

/**
 * 链配置
 */
export interface ChainConfig {
  chain: Chain;
  rpcUrl: string;
  strategyEngine: `0x${string}`;
  privateKey: `0x${string}`;
}

/**
 * Keeper 配置
 */
export interface KeeperConfig {
  pollIntervalMs: number;
  maxGasPriceGwei: bigint;
  maxRetries: number;
  retryDelayMs: number;
  failureAlertThreshold: number;
  webhookUrl?: string;
  minBalanceWei: bigint;  // 最低余额要求
}

/**
 * 获取链配置
 */
export function getChainConfig(chainName: string): ChainConfig {
  switch (chainName.toLowerCase()) {
    case 'base':
    case 'base-sepolia':
      return {
        chain: chainName === 'base' ? base : baseSepolia,
        rpcUrl: process.env.BASE_RPC_URL || 'https://sepolia.base.org',
        strategyEngine: (process.env.BASE_STRATEGY_ENGINE || '0xD8dE5e1883eD685374F12A7c3f80975cCc9c6591') as `0x${string}`,
        privateKey: (process.env.BASE_PRIVATE_KEY || process.env.PRIVATE_KEY || '0x') as `0x${string}`,
      };
    case 'bsc':
    case 'bsc-testnet':
      return {
        chain: chainName === 'bsc' ? bsc : bscTestnet,
        rpcUrl: process.env.BSC_RPC_URL || 'https://data-seed-prebsc-1-s1.binance.org:8545',
        strategyEngine: (process.env.BSC_STRATEGY_ENGINE || '0x') as `0x${string}`,
        privateKey: (process.env.BSC_PRIVATE_KEY || process.env.PRIVATE_KEY || '0x') as `0x${string}`,
      };
    default:
      throw new Error(`Unsupported chain: ${chainName}`);
  }
}

/**
 * 获取 Keeper 配置
 */
export function getKeeperConfig(): KeeperConfig {
  return {
    pollIntervalMs: parseInt(process.env.POLL_INTERVAL_MS || '15000'),
    maxGasPriceGwei: BigInt(process.env.MAX_GAS_PRICE_GWEI || '50'),
    maxRetries: parseInt(process.env.MAX_RETRIES || '3'),
    retryDelayMs: parseInt(process.env.RETRY_DELAY_MS || '1000'),
    failureAlertThreshold: parseInt(process.env.FAILURE_ALERT_THRESHOLD || '10'),
    webhookUrl: process.env.WEBHOOK_URL,
    // 最低余额要求：默认 0.01 ETH/BNB，用于支付 gas
    minBalanceWei: BigInt(process.env.MIN_BALANCE_WEI || '10000000000000000'),
  };
}

/**
 * 验证配置
 */
export function validateConfig(chainConfig: ChainConfig): void {
  // 验证 StrategyEngine 地址
  if (!chainConfig.strategyEngine || chainConfig.strategyEngine === '0x') {
    throw new Error('STRATEGY_ENGINE address not configured. Set BASE_STRATEGY_ENGINE or BSC_STRATEGY_ENGINE environment variable.');
  }
  if (!/^0x[a-fA-F0-9]{40}$/.test(chainConfig.strategyEngine)) {
    throw new Error(`Invalid STRATEGY_ENGINE address format: ${chainConfig.strategyEngine}`);
  }

  // 验证私钥
  if (!chainConfig.privateKey || chainConfig.privateKey === '0x') {
    throw new Error('PRIVATE_KEY not configured. Set PRIVATE_KEY, BASE_PRIVATE_KEY, or BSC_PRIVATE_KEY environment variable.');
  }
  // 私钥应该是 0x + 64 个十六进制字符
  if (!/^0x[a-fA-F0-9]{64}$/.test(chainConfig.privateKey)) {
    throw new Error('Invalid PRIVATE_KEY format. Expected 0x followed by 64 hex characters.');
  }

  // 验证 RPC URL
  if (!chainConfig.rpcUrl) {
    throw new Error('RPC_URL not configured.');
  }
}
