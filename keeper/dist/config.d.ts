import { Chain } from 'viem/chains';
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
    minBalanceWei: bigint;
}
/**
 * 获取链配置
 */
export declare function getChainConfig(chainName: string): ChainConfig;
/**
 * 获取 Keeper 配置
 */
export declare function getKeeperConfig(): KeeperConfig;
/**
 * 验证配置
 */
export declare function validateConfig(chainConfig: ChainConfig): void;
