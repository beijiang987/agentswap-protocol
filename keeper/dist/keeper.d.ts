import { Contracts } from './contracts.js';
import { KeeperConfig } from './config.js';
import { StrategyMonitor } from './monitor.js';
/**
 * Keeper 核心类
 * 负责轮询检查策略并执行
 */
export declare class Keeper {
    private contracts;
    private config;
    private monitor;
    private isRunning;
    private consecutiveFailures;
    private pendingNonce;
    constructor(contracts: Contracts, config: KeeperConfig, monitor: StrategyMonitor);
    /**
     * 启动 Keeper
     */
    start(): Promise<void>;
    /**
     * 停止 Keeper
     */
    stop(): void;
    /**
     * 轮询检查并执行策略
     */
    private poll;
    /**
     * 检查并执行所有可执行的策略
     */
    private checkAndExecuteStrategies;
    /**
     * 检查 gas 价格是否在可接受范围内
     */
    private checkGasPrice;
    /**
     * 批量检查策略是否可执行，并获取策略类型
     */
    private batchCheckUpkeep;
    /**
     * 执行单个策略
     */
    private executeStrategy;
    /**
     * 发送告警
     */
    private sendAlert;
    /**
     * 睡眠
     */
    private sleep;
}
