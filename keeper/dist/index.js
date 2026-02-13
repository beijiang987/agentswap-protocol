"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
const config_js_1 = require("./config.js");
const contracts_js_1 = require("./contracts.js");
const monitor_js_1 = require("./monitor.js");
const keeper_js_1 = require("./keeper.js");
const logger_js_1 = require("./logger.js");
/**
 * AgentSwap Keeper Bot
 *
 * 使用方法：
 * 1. 设置环境变量：
 *    export CHAIN=base-sepolia
 *    export BASE_STRATEGY_ENGINE=0x...
 *    export PRIVATE_KEY=0x...
 *
 * 2. 运行：
 *    npm run build && npm start
 *    或
 *    npm run dev
 */
async function main() {
    logger_js_1.logger.info('========================================');
    logger_js_1.logger.info('  AgentSwap Keeper Bot Starting...     ');
    logger_js_1.logger.info('========================================');
    // 获取链名称
    const chainName = process.env.CHAIN || 'base-sepolia';
    logger_js_1.logger.info(`Chain: ${chainName}`);
    // 获取配置
    const chainConfig = (0, config_js_1.getChainConfig)(chainName);
    const keeperConfig = (0, config_js_1.getKeeperConfig)();
    // 验证配置
    try {
        (0, config_js_1.validateConfig)(chainConfig);
    }
    catch (error) {
        logger_js_1.logger.error('Configuration validation failed', error);
        process.exit(1);
    }
    // 创建合约实例
    const contracts = (0, contracts_js_1.createContracts)(chainConfig);
    logger_js_1.logger.info('Keeper address:', contracts.walletClient.account.address);
    logger_js_1.logger.info('StrategyEngine:', contracts.strategyEngineAddress);
    // 验证 RPC 连接
    try {
        const blockNumber = await contracts.publicClient.getBlockNumber();
        logger_js_1.logger.info(`RPC connected, current block: ${blockNumber}`);
    }
    catch (error) {
        logger_js_1.logger.error('Failed to connect to RPC', error);
        logger_js_1.logger.error('Please check your RPC_URL configuration.');
        process.exit(1);
    }
    // 检查余额
    const balance = await contracts.publicClient.getBalance({
        address: contracts.walletClient.account.address,
    });
    const balanceEth = Number(balance) / 1e18;
    const minBalanceEth = Number(keeperConfig.minBalanceWei) / 1e18;
    logger_js_1.logger.info(`Balance: ${balanceEth.toFixed(4)} ${chainConfig.chain.nativeCurrency.symbol}`);
    logger_js_1.logger.info(`Minimum required: ${minBalanceEth.toFixed(4)} ${chainConfig.chain.nativeCurrency.symbol}`);
    if (balance < keeperConfig.minBalanceWei) {
        logger_js_1.logger.error(`Insufficient balance! Need at least ${minBalanceEth} ${chainConfig.chain.nativeCurrency.symbol}`);
        logger_js_1.logger.error('Please fund the keeper wallet before starting.');
        process.exit(1);
    }
    // 创建监控器
    const monitor = new monitor_js_1.StrategyMonitor(contracts.publicClient, contracts.strategyEngineAddress);
    // 创建 Keeper
    const keeper = new keeper_js_1.Keeper(contracts, keeperConfig, monitor);
    // 处理退出信号
    process.on('SIGINT', () => {
        logger_js_1.logger.info('Received SIGINT, shutting down...');
        keeper.stop();
        process.exit(0);
    });
    process.on('SIGTERM', () => {
        logger_js_1.logger.info('Received SIGTERM, shutting down...');
        keeper.stop();
        process.exit(0);
    });
    // 启动 Keeper
    await keeper.start();
}
// 运行
main().catch((error) => {
    logger_js_1.logger.error('Fatal error', error);
    process.exit(1);
});
