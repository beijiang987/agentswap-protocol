import { PublicClient } from 'viem';
/**
 * 策略监控器
 * 使用 Polling 模式监听链上事件，兼容所有 RPC 提供商
 */
export declare class StrategyMonitor {
    private activeStrategies;
    private publicClient;
    private strategyEngineAddress;
    private lastCheckedBlock;
    private pollTimer;
    private isInitialized;
    private isStopped;
    constructor(publicClient: PublicClient, strategyEngineAddress: `0x${string}`);
    /**
     * 获取活跃策略列表
     */
    getActiveStrategies(): bigint[];
    /**
     * 添加策略到监控列表
     */
    addStrategy(strategyId: bigint): void;
    /**
     * 从监控列表移除策略
     */
    removeStrategy(strategyId: bigint): void;
    /**
     * 初始化：获取历史策略并开始轮询事件
     */
    initialize(): Promise<void>;
    /**
     * 分批加载历史事件
     */
    private loadHistoricalEvents;
    /**
     * 开始轮询事件
     */
    private startPolling;
    /**
     * 轮询新事件
     */
    private pollEvents;
    /**
     * 停止监控
     */
    stop(): void;
}
