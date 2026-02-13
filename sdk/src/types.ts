/**
 * AgentSwap SDK 类型定义
 */

/**
 * 支持的链
 */
export type SupportedChain = 'base' | 'base-sepolia' | 'bsc' | 'bsc-testnet';

/**
 * SDK 配置
 */
export interface AgentSwapConfig {
  /** 链名称 */
  chain: SupportedChain;
  /** 自定义 RPC URL */
  rpcUrl?: string;
  /** 私钥（服务端使用）*/
  privateKey?: `0x${string}`;
  /** 1inch API Key（可选）*/
  oneInchApiKey?: string;
}

/**
 * Agent 信息
 */
export interface AgentInfo {
  /** 拥有者地址 */
  owner: `0x${string}`;
  /** 元数据 URI */
  metadataURI: string;
  /** 注册时间戳 */
  registeredAt: bigint;
  /** 是否激活 */
  isActive: boolean;
}

/**
 * 策略类型
 */
export enum StrategyType {
  LIMIT_ORDER = 0,
  DCA = 1,
  TAKE_PROFIT = 2,
  STOP_LOSS = 3,
}

/**
 * 策略信息
 */
export interface Strategy {
  /** 策略类型 */
  strategyType: StrategyType;
  /** AgentAccount 地址 */
  agentAccountAddress: `0x${string}`;
  /** Agent tokenId */
  agentTokenId: bigint;
  /** 输入 token */
  tokenIn: `0x${string}`;
  /** 输出 token */
  tokenOut: `0x${string}`;
  /** 输入金额 */
  amountIn: bigint;
  /** 目标价格 */
  targetPrice: bigint;
  /** 执行间隔（秒）*/
  interval: bigint;
  /** 上次执行时间 */
  lastExecuted: bigint;
  /** 最大执行次数 */
  maxExecutions: bigint;
  /** 已执行次数 */
  executionCount: bigint;
  /** 滑点容忍度（基点）*/
  slippageBps: bigint;
  /** 是否激活 */
  isActive: boolean;
  /** 创建者 */
  creator: `0x${string}`;
}

/**
 * 信誉数据
 */
export interface ReputationData {
  /** 信誉分数 */
  score: bigint;
  /** 总交易数 */
  totalTrades: bigint;
  /** 成功交易数 */
  successfulTrades: bigint;
  /** 评价数量 */
  reviewCount: bigint;
  /** 评价总分 */
  totalReviewScore: bigint;
}

/**
 * Swap 参数
 */
export interface SwapParams {
  /** AgentAccount 地址 */
  agentAccount: `0x${string}`;
  /** Agent tokenId */
  agentTokenId: bigint;
  /** 输入 token */
  tokenIn: `0x${string}`;
  /** 输出 token */
  tokenOut: `0x${string}`;
  /** 输入金额 */
  amountIn: bigint;
  /** 最小输出金额 */
  minAmountOut?: bigint;
  /** 滑点（基点，默认 50 = 0.5%）*/
  slippageBps?: number;
  /** 路由类型（0=自动, 1=1inch, 2=Uniswap V3）*/
  routerType?: 0 | 1 | 2;
  /** Uniswap V3 费率（500=0.05%, 3000=0.3%, 10000=1%）*/
  feeTier?: number;
  /** 1inch 路由数据（如果使用 1inch）*/
  routerData?: `0x${string}`;
}

/**
 * 创建策略参数
 */
export interface CreateStrategyParams {
  /** 策略类型 */
  type: 'LIMIT_ORDER' | 'DCA' | 'TAKE_PROFIT' | 'STOP_LOSS';
  /** AgentAccount 地址 */
  agentAccount: `0x${string}`;
  /** Agent tokenId */
  agentTokenId: bigint;
  /** 输入 token */
  tokenIn: `0x${string}`;
  /** 输出 token */
  tokenOut: `0x${string}`;
  /** 输入金额 */
  amountIn: bigint;
  /** 目标价格（限价单、止盈止损需要）*/
  targetPrice?: bigint;
  /** 执行间隔（秒，DCA 需要）*/
  interval?: number;
  /** 最大执行次数 */
  maxExecutions?: number;
  /** 滑点（基点）*/
  slippageBps?: number;
}

/**
 * 创建账户参数
 */
export interface CreateAccountParams {
  /** 授权的 Agent 地址 */
  agentAddress: `0x${string}`;
  /** Agent tokenId */
  agentTokenId: bigint;
  /** 单笔限额（USD，8位精度，默认 1000 USD = 1000 * 10^8）*/
  perTxLimitUSD?: bigint;
  /** 每日限额（USD，8位精度，默认 10000 USD = 10000 * 10^8）*/
  dailyLimitUSD?: bigint;
  /** 允许的 token 白名单 */
  allowedTokens?: `0x${string}`[];
  /** 额外授权的 Agent 地址（如 StrategyEngine）*/
  additionalAgents?: `0x${string}`[];
}

/**
 * 交易结果
 */
export interface TransactionResult {
  /** 交易哈希 */
  txHash: `0x${string}`;
}

/**
 * Swap 结果
 */
export interface SwapResult extends TransactionResult {
  /** 输出金额 */
  amountOut: bigint;
}

/**
 * 1inch 报价
 */
export interface Quote1inch {
  /** 预估输出金额 */
  amountOut: bigint;
  /** 路由数据 */
  routerData: `0x${string}`;
}
