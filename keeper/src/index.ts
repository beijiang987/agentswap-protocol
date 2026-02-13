import { getChainConfig, getKeeperConfig, validateConfig } from './config.js';
import { createContracts } from './contracts.js';
import { StrategyMonitor } from './monitor.js';
import { Keeper } from './keeper.js';
import { logger } from './logger.js';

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
async function main(): Promise<void> {
  logger.info('========================================');
  logger.info('  AgentSwap Keeper Bot Starting...     ');
  logger.info('========================================');

  // 获取链名称
  const chainName = process.env.CHAIN || 'base-sepolia';
  logger.info(`Chain: ${chainName}`);

  // 获取配置
  const chainConfig = getChainConfig(chainName);
  const keeperConfig = getKeeperConfig();

  // 验证配置
  try {
    validateConfig(chainConfig);
  } catch (error) {
    logger.error('Configuration validation failed', error);
    process.exit(1);
  }

  // 创建合约实例
  const contracts = createContracts(chainConfig);

  logger.info('Keeper address:', contracts.walletClient.account!.address);
  logger.info('StrategyEngine:', contracts.strategyEngineAddress);

  // 验证 RPC 连接
  try {
    const blockNumber = await contracts.publicClient.getBlockNumber();
    logger.info(`RPC connected, current block: ${blockNumber}`);
  } catch (error) {
    logger.error('Failed to connect to RPC', error);
    logger.error('Please check your RPC_URL configuration.');
    process.exit(1);
  }

  // 检查余额
  const balance = await contracts.publicClient.getBalance({
    address: contracts.walletClient.account!.address,
  });
  const balanceEth = Number(balance) / 1e18;
  const minBalanceEth = Number(keeperConfig.minBalanceWei) / 1e18;
  logger.info(`Balance: ${balanceEth.toFixed(4)} ${chainConfig.chain.nativeCurrency.symbol}`);
  logger.info(`Minimum required: ${minBalanceEth.toFixed(4)} ${chainConfig.chain.nativeCurrency.symbol}`);

  if (balance < keeperConfig.minBalanceWei) {
    logger.error(`Insufficient balance! Need at least ${minBalanceEth} ${chainConfig.chain.nativeCurrency.symbol}`);
    logger.error('Please fund the keeper wallet before starting.');
    process.exit(1);
  }

  // 创建监控器
  const monitor = new StrategyMonitor(
    contracts.publicClient,
    contracts.strategyEngineAddress
  );

  // 创建 Keeper
  const keeper = new Keeper(contracts, keeperConfig, monitor);

  // 处理退出信号
  process.on('SIGINT', () => {
    logger.info('Received SIGINT, shutting down...');
    keeper.stop();
    process.exit(0);
  });

  process.on('SIGTERM', () => {
    logger.info('Received SIGTERM, shutting down...');
    keeper.stop();
    process.exit(0);
  });

  // 启动 Keeper
  await keeper.start();
}

// 运行
main().catch((error) => {
  logger.error('Fatal error', error);
  process.exit(1);
});
