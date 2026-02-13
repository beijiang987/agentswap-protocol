import { PublicClient, parseAbiItem } from 'viem';
import { logger } from './logger.js';
import { strategyEngineAbi } from './contracts.js';

/**
 * 配置常量
 */
const EVENT_POLL_INTERVAL_MS = 15_000;  // 每 15 秒轮询一次事件
const MAX_BLOCK_RANGE = 5000n;          // 每次查询最大区块范围（避免 RPC 限制）
const LOOKBACK_BLOCKS = 1000n;          // 初始化时回溯的区块数

/**
 * 策略监控器
 * 使用 Polling 模式监听链上事件，兼容所有 RPC 提供商
 */
export class StrategyMonitor {
  private activeStrategies: Set<bigint> = new Set();
  private publicClient: PublicClient;
  private strategyEngineAddress: `0x${string}`;
  private lastCheckedBlock: bigint = BigInt(0);
  private pollTimer: NodeJS.Timeout | null = null;
  private isInitialized: boolean = false;
  private isStopped: boolean = false;

  constructor(
    publicClient: PublicClient,
    strategyEngineAddress: `0x${string}`
  ) {
    this.publicClient = publicClient;
    this.strategyEngineAddress = strategyEngineAddress;
  }

  /**
   * 获取活跃策略列表
   */
  getActiveStrategies(): bigint[] {
    return Array.from(this.activeStrategies);
  }

  /**
   * 添加策略到监控列表
   */
  addStrategy(strategyId: bigint): void {
    this.activeStrategies.add(strategyId);
    logger.debug(`Added strategy ${strategyId} to monitor`);
  }

  /**
   * 从监控列表移除策略
   */
  removeStrategy(strategyId: bigint): void {
    this.activeStrategies.delete(strategyId);
    logger.debug(`Removed strategy ${strategyId} from monitor`);
  }

  /**
   * 初始化：获取历史策略并开始轮询事件
   */
  async initialize(): Promise<void> {
    logger.info('Initializing strategy monitor (polling mode)...');

    try {
      // 获取当前区块号
      const currentBlock = await this.publicClient.getBlockNumber();

      // 从最近 LOOKBACK_BLOCKS 个区块开始查询
      const startBlock = currentBlock > LOOKBACK_BLOCKS ? currentBlock - LOOKBACK_BLOCKS : BigInt(0);

      logger.info(`Loading strategies from block ${startBlock} to ${currentBlock}...`);

      // 分批查询历史事件（避免超过 RPC 限制）
      await this.loadHistoricalEvents(startBlock, currentBlock);

      // 设置下次查询的起始区块
      this.lastCheckedBlock = currentBlock + BigInt(1);

      logger.info(`Loaded ${this.activeStrategies.size} active strategies`);

      // 开始轮询新事件
      this.startPolling();

      this.isInitialized = true;
    } catch (error) {
      logger.error('Failed to initialize strategy monitor', error);
      // 即使初始化失败，也开始轮询（策略列表为空）
      this.startPolling();
    }
  }

  /**
   * 分批加载历史事件
   */
  private async loadHistoricalEvents(fromBlock: bigint, toBlock: bigint): Promise<void> {
    let currentFrom = fromBlock;

    while (currentFrom <= toBlock) {
      const currentTo = currentFrom + MAX_BLOCK_RANGE > toBlock
        ? toBlock
        : currentFrom + MAX_BLOCK_RANGE;

      try {
        // 查询 StrategyCreated 事件
        const createdLogs = await this.publicClient.getLogs({
          address: this.strategyEngineAddress,
          event: parseAbiItem('event StrategyCreated(uint256 indexed strategyId, address indexed creator, uint8 strategyType, address agentAccountAddress)'),
          fromBlock: currentFrom,
          toBlock: currentTo,
        });

        // 查询 StrategyCancelled 事件
        const cancelledLogs = await this.publicClient.getLogs({
          address: this.strategyEngineAddress,
          event: parseAbiItem('event StrategyCancelled(uint256 indexed strategyId)'),
          fromBlock: currentFrom,
          toBlock: currentTo,
        });

        // 处理创建事件
        for (const log of createdLogs) {
          const strategyId = log.args.strategyId as bigint;
          this.activeStrategies.add(strategyId);
        }

        // 处理取消事件
        for (const log of cancelledLogs) {
          const strategyId = log.args.strategyId as bigint;
          this.activeStrategies.delete(strategyId);
        }

        logger.debug(`Loaded events from block ${currentFrom} to ${currentTo}`);
      } catch (error) {
        logger.warn(`Failed to load events from block ${currentFrom} to ${currentTo}`, error);
        // 继续处理下一批，不中断
      }

      currentFrom = currentTo + BigInt(1);
    }
  }

  /**
   * 开始轮询事件
   */
  private startPolling(): void {
    if (this.pollTimer) {
      clearInterval(this.pollTimer);
    }

    this.pollTimer = setInterval(async () => {
      if (!this.isStopped) {
        await this.pollEvents();
      }
    }, EVENT_POLL_INTERVAL_MS);

    logger.info(`Started event polling (interval: ${EVENT_POLL_INTERVAL_MS}ms)`);
  }

  /**
   * 轮询新事件
   */
  private async pollEvents(): Promise<void> {
    try {
      const currentBlock = await this.publicClient.getBlockNumber();

      // 如果没有新区块，跳过
      if (currentBlock < this.lastCheckedBlock) {
        return;
      }

      // 限制单次查询范围
      const toBlock = this.lastCheckedBlock + MAX_BLOCK_RANGE > currentBlock
        ? currentBlock
        : this.lastCheckedBlock + MAX_BLOCK_RANGE;

      // 查询 StrategyCreated 事件
      const createdLogs = await this.publicClient.getLogs({
        address: this.strategyEngineAddress,
        event: parseAbiItem('event StrategyCreated(uint256 indexed strategyId, address indexed creator, uint8 strategyType, address agentAccountAddress)'),
        fromBlock: this.lastCheckedBlock,
        toBlock: toBlock,
      });

      // 查询 StrategyCancelled 事件
      const cancelledLogs = await this.publicClient.getLogs({
        address: this.strategyEngineAddress,
        event: parseAbiItem('event StrategyCancelled(uint256 indexed strategyId)'),
        fromBlock: this.lastCheckedBlock,
        toBlock: toBlock,
      });

      // 查询 StrategyExecuted 事件（用于日志）
      const executedLogs = await this.publicClient.getLogs({
        address: this.strategyEngineAddress,
        event: parseAbiItem('event StrategyExecuted(uint256 indexed strategyId, uint256 amountIn, uint256 amountOut, uint256 executionCount)'),
        fromBlock: this.lastCheckedBlock,
        toBlock: toBlock,
      });

      // 处理创建事件
      for (const log of createdLogs) {
        const strategyId = log.args.strategyId as bigint;
        this.addStrategy(strategyId);
        logger.info(`New strategy created: ${strategyId}`);
      }

      // 处理取消事件
      for (const log of cancelledLogs) {
        const strategyId = log.args.strategyId as bigint;
        this.removeStrategy(strategyId);
        logger.info(`Strategy cancelled: ${strategyId}`);
      }

      // 记录执行事件
      for (const log of executedLogs) {
        const strategyId = log.args.strategyId as bigint;
        logger.info(`Strategy executed: ${strategyId}`, {
          amountIn: log.args.amountIn?.toString(),
          amountOut: log.args.amountOut?.toString(),
          executionCount: log.args.executionCount?.toString(),
        });
      }

      // 更新最后检查的区块
      this.lastCheckedBlock = toBlock + BigInt(1);

      // 只在有事件时打印日志
      const totalEvents = createdLogs.length + cancelledLogs.length + executedLogs.length;
      if (totalEvents > 0) {
        logger.debug(`Polled blocks ${this.lastCheckedBlock - BigInt(1)} - found ${totalEvents} events`);
      }
    } catch (error) {
      logger.error('Failed to poll events', error);
      // 不更新 lastCheckedBlock，下次重试
    }
  }

  /**
   * 停止监控
   */
  stop(): void {
    this.isStopped = true;
    if (this.pollTimer) {
      clearInterval(this.pollTimer);
      this.pollTimer = null;
    }
    this.isInitialized = false;
    logger.info('Stopped strategy monitor');
  }
}
