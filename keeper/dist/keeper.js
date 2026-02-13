"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.Keeper = void 0;
const contracts_js_1 = require("./contracts.js");
const logger_js_1 = require("./logger.js");
/**
 * 策略类型枚举（与合约保持一致）
 */
var StrategyType;
(function (StrategyType) {
    StrategyType[StrategyType["LIMIT_ORDER"] = 0] = "LIMIT_ORDER";
    StrategyType[StrategyType["DCA"] = 1] = "DCA";
    StrategyType[StrategyType["TAKE_PROFIT"] = 2] = "TAKE_PROFIT";
    StrategyType[StrategyType["STOP_LOSS"] = 3] = "STOP_LOSS";
})(StrategyType || (StrategyType = {}));
/**
 * 策略优先级（数字越小优先级越高）
 */
const STRATEGY_PRIORITY = {
    [StrategyType.STOP_LOSS]: 0, // 最高优先级 - 止损
    [StrategyType.TAKE_PROFIT]: 1, // 止盈
    [StrategyType.LIMIT_ORDER]: 2, // 限价单
    [StrategyType.DCA]: 3, // DCA 最低优先级
};
/**
 * Keeper 核心类
 * 负责轮询检查策略并执行
 */
class Keeper {
    contracts;
    config;
    monitor;
    isRunning = false;
    consecutiveFailures = 0;
    pendingNonce = null; // Nonce 管理
    constructor(contracts, config, monitor) {
        this.contracts = contracts;
        this.config = config;
        this.monitor = monitor;
    }
    /**
     * 启动 Keeper
     */
    async start() {
        if (this.isRunning) {
            logger_js_1.logger.warn('Keeper is already running');
            return;
        }
        this.isRunning = true;
        logger_js_1.logger.info('Starting keeper...', {
            pollInterval: this.config.pollIntervalMs,
            maxGasPrice: this.config.maxGasPriceGwei.toString(),
        });
        // 初始化监控器
        await this.monitor.initialize();
        // 开始轮询
        this.poll();
    }
    /**
     * 停止 Keeper
     */
    stop() {
        this.isRunning = false;
        this.monitor.stop();
        logger_js_1.logger.info('Keeper stopped');
    }
    /**
     * 轮询检查并执行策略
     */
    async poll() {
        while (this.isRunning) {
            try {
                await this.checkAndExecuteStrategies();
                this.consecutiveFailures = 0;
            }
            catch (error) {
                this.consecutiveFailures++;
                logger_js_1.logger.error('Poll cycle failed', error);
                // 检查是否需要告警
                if (this.consecutiveFailures >= this.config.failureAlertThreshold) {
                    await this.sendAlert(`Keeper has failed ${this.consecutiveFailures} consecutive times`);
                }
            }
            // 每次 poll 周期结束后重置 nonce，下次重新从链上获取
            this.pendingNonce = null;
            // 等待下一个轮询周期
            await this.sleep(this.config.pollIntervalMs);
        }
    }
    /**
     * 检查并执行所有可执行的策略
     */
    async checkAndExecuteStrategies() {
        try {
            const strategies = this.monitor.getActiveStrategies();
            if (strategies.length === 0) {
                logger_js_1.logger.debug('No active strategies to check');
                return;
            }
            logger_js_1.logger.debug(`Checking ${strategies.length} strategies...`);
            // 批量检查策略（使用 multicall 优化）
            const executableStrategies = await this.batchCheckUpkeep(strategies);
            if (executableStrategies.length === 0) {
                logger_js_1.logger.debug('No strategies ready for execution');
                return;
            }
            // 按优先级排序：STOP_LOSS > TAKE_PROFIT > LIMIT_ORDER > DCA
            executableStrategies.sort((a, b) => {
                const priorityA = STRATEGY_PRIORITY[a.strategyType] ?? 99;
                const priorityB = STRATEGY_PRIORITY[b.strategyType] ?? 99;
                return priorityA - priorityB;
            });
            logger_js_1.logger.info(`Found ${executableStrategies.length} strategies ready for execution`);
            // 顺序执行策略（确保 nonce 正确）
            for (const { strategyId } of executableStrategies) {
                // 每个策略执行前检查 gas 价格
                const gasPriceOk = await this.checkGasPrice();
                if (!gasPriceOk) {
                    logger_js_1.logger.warn('Gas price too high, stopping execution for this cycle');
                    break;
                }
                await this.executeStrategy(strategyId);
            }
        }
        catch (error) {
            // 异常兜底，确保 poll 循环不会中断
            logger_js_1.logger.error('checkAndExecuteStrategies failed', error);
            // 重置 nonce 状态
            this.pendingNonce = null;
        }
    }
    /**
     * 检查 gas 价格是否在可接受范围内
     */
    async checkGasPrice() {
        try {
            const gasPrice = await this.contracts.publicClient.getGasPrice();
            const gasPriceGwei = BigInt(gasPrice) / BigInt(1e9);
            if (gasPriceGwei > this.config.maxGasPriceGwei) {
                logger_js_1.logger.warn(`Gas price too high: ${gasPriceGwei} gwei > ${this.config.maxGasPriceGwei} gwei`);
                return false;
            }
            return true;
        }
        catch (error) {
            logger_js_1.logger.error('Failed to get gas price', error);
            return false;
        }
    }
    /**
     * 批量检查策略是否可执行，并获取策略类型
     */
    async batchCheckUpkeep(strategyIds) {
        const executable = [];
        // 批量调用 checkUpkeep
        const checkUpkeepCalls = strategyIds.map((id) => ({
            address: this.contracts.strategyEngineAddress,
            abi: contracts_js_1.strategyEngineAbi,
            functionName: 'checkUpkeep',
            args: [id],
        }));
        try {
            const results = await this.contracts.publicClient.multicall({
                contracts: checkUpkeepCalls,
            });
            // 收集可执行的策略 ID
            const executableIds = [];
            for (let i = 0; i < results.length; i++) {
                const result = results[i];
                if (result.status === 'success') {
                    const [canExecute] = result.result;
                    if (canExecute) {
                        executableIds.push(strategyIds[i]);
                    }
                }
            }
            // 批量获取策略类型
            if (executableIds.length > 0) {
                const getStrategyCalls = executableIds.map((id) => ({
                    address: this.contracts.strategyEngineAddress,
                    abi: contracts_js_1.strategyEngineAbi,
                    functionName: 'getStrategy',
                    args: [id],
                }));
                const strategyResults = await this.contracts.publicClient.multicall({
                    contracts: getStrategyCalls,
                });
                for (let i = 0; i < strategyResults.length; i++) {
                    const result = strategyResults[i];
                    if (result.status === 'success') {
                        const strategy = result.result;
                        executable.push({
                            strategyId: executableIds[i],
                            strategyType: strategy.strategyType,
                        });
                    }
                    else {
                        // 如果获取策略类型失败，默认使用最低优先级
                        executable.push({
                            strategyId: executableIds[i],
                            strategyType: StrategyType.DCA,
                        });
                    }
                }
            }
        }
        catch (error) {
            logger_js_1.logger.error('Batch checkUpkeep failed, falling back to single calls', error);
            // 降级为单个调用
            for (const strategyId of strategyIds) {
                try {
                    const [canExecute] = await this.contracts.publicClient.readContract({
                        address: this.contracts.strategyEngineAddress,
                        abi: contracts_js_1.strategyEngineAbi,
                        functionName: 'checkUpkeep',
                        args: [strategyId],
                    });
                    if (canExecute) {
                        // 获取策略类型
                        try {
                            const strategy = await this.contracts.publicClient.readContract({
                                address: this.contracts.strategyEngineAddress,
                                abi: contracts_js_1.strategyEngineAbi,
                                functionName: 'getStrategy',
                                args: [strategyId],
                            });
                            executable.push({
                                strategyId,
                                strategyType: strategy.strategyType,
                            });
                        }
                        catch {
                            executable.push({
                                strategyId,
                                strategyType: StrategyType.DCA,
                            });
                        }
                    }
                }
                catch {
                    // 忽略单个策略的错误
                }
            }
        }
        return executable;
    }
    /**
     * 执行单个策略
     */
    async executeStrategy(strategyId) {
        logger_js_1.logger.info(`Executing strategy ${strategyId}...`);
        let attempt = 0;
        while (attempt < this.config.maxRetries) {
            attempt++;
            try {
                // 获取 nonce（如果还没有的话）
                if (this.pendingNonce === null) {
                    this.pendingNonce = await this.contracts.publicClient.getTransactionCount({
                        address: this.contracts.walletClient.account.address,
                    });
                    logger_js_1.logger.debug(`Fetched nonce from chain: ${this.pendingNonce}`);
                }
                // 估算 gas
                const gasEstimate = await this.contracts.publicClient.estimateContractGas({
                    address: this.contracts.strategyEngineAddress,
                    abi: contracts_js_1.strategyEngineAbi,
                    functionName: 'executeStrategy',
                    args: [strategyId],
                    account: this.contracts.walletClient.account,
                });
                // 发送交易
                const hash = await this.contracts.walletClient.writeContract({
                    address: this.contracts.strategyEngineAddress,
                    abi: contracts_js_1.strategyEngineAbi,
                    functionName: 'executeStrategy',
                    args: [strategyId],
                    chain: this.contracts.chain,
                    account: this.contracts.walletClient.account,
                    gas: (gasEstimate * BigInt(120)) / BigInt(100), // 增加 20% gas 余量
                    nonce: this.pendingNonce,
                });
                // 成功发送，递增 nonce 供下一笔交易使用
                this.pendingNonce = this.pendingNonce + 1;
                logger_js_1.logger.debug(`Nonce incremented to: ${this.pendingNonce}`);
                logger_js_1.logger.success(`Strategy ${strategyId} executed`, { txHash: hash });
                // 等待交易确认
                const receipt = await this.contracts.publicClient.waitForTransactionReceipt({
                    hash,
                    confirmations: 1,
                });
                if (receipt.status === 'success') {
                    logger_js_1.logger.success(`Strategy ${strategyId} confirmed`, {
                        blockNumber: receipt.blockNumber.toString(),
                        gasUsed: receipt.gasUsed.toString(),
                    });
                    return;
                }
                else {
                    logger_js_1.logger.error(`Strategy ${strategyId} reverted`);
                    // 交易 revert 不需要重置 nonce，因为交易已上链
                }
            }
            catch (error) {
                const errorMsg = error?.message || error?.toString() || '';
                logger_js_1.logger.error(`Attempt ${attempt}/${this.config.maxRetries} failed for strategy ${strategyId}`, error);
                // 检测 nonce 相关错误
                const isNonceError = errorMsg.toLowerCase().includes('nonce') ||
                    errorMsg.toLowerCase().includes('replacement transaction') ||
                    errorMsg.toLowerCase().includes('already known');
                if (isNonceError) {
                    logger_js_1.logger.warn('Nonce error detected, will refresh nonce from chain');
                }
                // 交易失败，重置 nonce，强制下次从链上重新获取
                this.pendingNonce = null;
                // 如果是 gas estimation 失败或执行 revert，策略可能已不可执行，跳过重试
                if (errorMsg.includes('execution reverted') || errorMsg.includes('gas required exceeds')) {
                    logger_js_1.logger.warn(`Strategy ${strategyId} may no longer be executable, skipping retries`);
                    break;
                }
                // 指数退避
                if (attempt < this.config.maxRetries) {
                    const delay = this.config.retryDelayMs * Math.pow(2, attempt - 1);
                    await this.sleep(delay);
                }
            }
        }
        logger_js_1.logger.error(`Failed to execute strategy ${strategyId} after ${this.config.maxRetries} attempts`);
    }
    /**
     * 发送告警
     */
    async sendAlert(message) {
        logger_js_1.logger.error(`ALERT: ${message}`);
        // 如果配置了 webhook，发送告警
        if (this.config.webhookUrl) {
            try {
                await fetch(this.config.webhookUrl, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({
                        text: `[AgentSwap Keeper] ${message}`,
                        timestamp: new Date().toISOString(),
                    }),
                });
            }
            catch (error) {
                logger_js_1.logger.error('Failed to send webhook alert', error);
            }
        }
    }
    /**
     * 睡眠
     */
    sleep(ms) {
        return new Promise((resolve) => setTimeout(resolve, ms));
    }
}
exports.Keeper = Keeper;
