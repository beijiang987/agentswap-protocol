import {
  createPublicClient,
  createWalletClient,
  http,
  PublicClient,
  WalletClient,
  Chain,
  encodeFunctionData,
  decodeEventLog,
} from 'viem';
import { privateKeyToAccount } from 'viem/accounts';
import { baseSepolia, bscTestnet, base, bsc } from 'viem/chains';

import {
  AgentSwapConfig,
  AgentInfo,
  Strategy,
  StrategyType,
  ReputationData,
  SwapParams,
  SwapResult,
  CreateStrategyParams,
  CreateAccountParams,
  TransactionResult,
  Quote1inch,
} from './types.js';

import {
  ADDRESSES,
  DEFAULT_RPC_URLS,
  CHAIN_IDS,
  ONEINCH_API_URL,
  AGENT_REGISTRY_ABI,
  AGENT_ACCOUNT_FACTORY_ABI,
  AGENT_ACCOUNT_ABI,
  SWAP_ROUTER_ABI,
  STRATEGY_ENGINE_ABI,
  AGENT_RANK_ABI,
  ERC20_ABI,
} from './constants.js';

/**
 * AgentSwap SDK 主类
 */
export class AgentSwap {
  private publicClient: PublicClient;
  private walletClient: WalletClient | null = null;
  private chain: Chain;
  private addresses: typeof ADDRESSES['base-sepolia'];
  private oneInchApiKey?: string;

  constructor(config: AgentSwapConfig) {
    // 设置链
    this.chain = this.getChain(config.chain);
    this.addresses = ADDRESSES[config.chain];
    this.oneInchApiKey = config.oneInchApiKey;

    // 创建 public client
    const rpcUrl = config.rpcUrl || DEFAULT_RPC_URLS[config.chain];
    this.publicClient = createPublicClient({
      chain: this.chain,
      transport: http(rpcUrl),
    });

    // 如果提供了私钥，创建 wallet client
    if (config.privateKey) {
      const account = privateKeyToAccount(config.privateKey);
      this.walletClient = createWalletClient({
        account,
        chain: this.chain,
        transport: http(rpcUrl),
      });
    }
  }

  // ============ Agent 注册 ============

  /**
   * 注册新 Agent
   */
  async registerAgent(metadataURI: string): Promise<{ tokenId: bigint; txHash: `0x${string}` }> {
    this.requireWallet();

    const hash = await this.walletClient!.writeContract({
      address: this.addresses.AgentRegistry,
      abi: AGENT_REGISTRY_ABI,
      functionName: 'registerAgent',
      args: [metadataURI],
    });

    const receipt = await this.publicClient.waitForTransactionReceipt({ hash });

    // 从事件中提取 tokenId
    const logs = receipt.logs;
    // AgentRegistered(indexed uint256 tokenId, indexed address owner, string metadataURI)
    const tokenId = logs[0]?.topics[1] ? BigInt(logs[0].topics[1]) : BigInt(0);

    return { tokenId, txHash: hash };
  }

  /**
   * 获取 Agent 信息
   */
  async getAgentInfo(tokenId: bigint): Promise<AgentInfo> {
    const result = await this.publicClient.readContract({
      address: this.addresses.AgentRegistry,
      abi: AGENT_REGISTRY_ABI,
      functionName: 'getAgentInfo',
      args: [tokenId],
    }) as any;

    return {
      owner: result.owner,
      metadataURI: result.metadataURI,
      registeredAt: result.registeredAt,
      isActive: result.isActive,
    };
  }

  /**
   * 检查是否是已注册的 Agent
   */
  async isRegisteredAgent(tokenId: bigint): Promise<boolean> {
    return this.publicClient.readContract({
      address: this.addresses.AgentRegistry,
      abi: AGENT_REGISTRY_ABI,
      functionName: 'isRegisteredAgent',
      args: [tokenId],
    }) as Promise<boolean>;
  }

  // ============ 账户管理 ============

  /**
   * 创建 AgentAccount
   */
  async createAccount(params: CreateAccountParams): Promise<{ accountAddress: `0x${string}`; txHash: `0x${string}` }> {
    this.requireWallet();

    const owner = this.walletClient!.account!.address;

    // 默认值
    const perTxLimit = params.perTxLimitUSD ?? BigInt(1000) * BigInt(10 ** 8);  // 1000 USD
    const dailyLimit = params.dailyLimitUSD ?? BigInt(10000) * BigInt(10 ** 8); // 10000 USD
    const tokenWhitelist = params.allowedTokens ?? [];
    const additionalAgents = params.additionalAgents ?? [this.addresses.StrategyEngine];

    const hash = await this.walletClient!.writeContract({
      address: this.addresses.AgentAccountFactory,
      abi: AGENT_ACCOUNT_FACTORY_ABI,
      functionName: 'createAccount',
      args: [
        owner,
        params.agentAddress,
        params.agentTokenId,
        perTxLimit,
        dailyLimit,
        tokenWhitelist,
        additionalAgents,
      ],
    });

    const receipt = await this.publicClient.waitForTransactionReceipt({ hash });

    // 从事件中提取账户地址
    const logs = receipt.logs;
    const accountAddress = logs[0]?.topics[1]
      ? (`0x${logs[0].topics[1].slice(26)}` as `0x${string}`)
      : ('0x0' as `0x${string}`);

    return { accountAddress, txHash: hash };
  }

  /**
   * 获取 Agent 对应的账户地址
   */
  async getAccountByAgent(tokenId: bigint): Promise<`0x${string}`> {
    return this.publicClient.readContract({
      address: this.addresses.AgentAccountFactory,
      abi: AGENT_ACCOUNT_FACTORY_ABI,
      functionName: 'getAccountByAgent',
      args: [tokenId],
    }) as Promise<`0x${string}`>;
  }

  // ============ Swap ============

  /**
   * 执行 Swap
   * 流程：1. 通过 AgentAccount.execute() 授权 tokenIn 给 SwapRouter
   *       2. 调用 SwapRouter.swap() 执行交换
   */
  async swap(params: SwapParams): Promise<SwapResult> {
    this.requireWallet();

    // 初始化 swap 参数
    let minAmountOut = params.minAmountOut ?? BigInt(0);
    let routerType = params.routerType ?? 0;
    let routerData = params.routerData ?? ('0x' as `0x${string}`);

    // 如果没有指定 minAmountOut，自动调用 1inch 获取报价
    if (!params.minAmountOut && params.amountIn > BigInt(0) && this.oneInchApiKey) {
      try {
        const quote = await this.get1inchQuote({
          tokenIn: params.tokenIn,
          tokenOut: params.tokenOut,
          amountIn: params.amountIn,
        });
        const slippage = params.slippageBps ?? 50; // 默认 0.5%
        minAmountOut = (quote.amountOut * BigInt(10000 - slippage)) / BigInt(10000);

        // 如果用户没有指定 routerData，使用 1inch 的路由
        if (!params.routerData) {
          routerData = quote.routerData;
          routerType = 1; // 使用 1inch
        }
      } catch {
        // 1inch 不可用时 fallback 到 Uniswap，minAmountOut = 0
        minAmountOut = BigInt(0);
      }
    }

    // Step 1: 通过 AgentAccount.execute() 授权 tokenIn 给 SwapRouter
    const approveData = encodeFunctionData({
      abi: ERC20_ABI,
      functionName: 'approve',
      args: [this.addresses.SwapRouter, params.amountIn],
    });

    await this.walletClient!.writeContract({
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
      minAmountOut,
      routerType,
      feeTier: params.feeTier ?? 0,
      routerData,
    };

    // 编码 swap calldata
    const swapCalldata = encodeFunctionData({
      abi: SWAP_ROUTER_ABI,
      functionName: 'swap',
      args: [swapParams],
    });

    // 通过 AgentAccount.execute() 调用 SwapRouter.swap()
    const hash = await this.walletClient!.writeContract({
      address: params.agentAccount,
      abi: AGENT_ACCOUNT_ABI,
      functionName: 'execute',
      args: [this.addresses.SwapRouter, BigInt(0), swapCalldata],
    });

    const receipt = await this.publicClient.waitForTransactionReceipt({ hash });

    // 从 SwapExecuted 事件中解析 amountOut
    let amountOut = BigInt(0);
    for (const log of receipt.logs) {
      try {
        const event = decodeEventLog({
          abi: SWAP_ROUTER_ABI,
          data: log.data,
          topics: log.topics,
        });
        if (event.eventName === 'SwapExecuted' && event.args) {
          amountOut = (event.args as { amountOut: bigint }).amountOut;
          break;
        }
      } catch {
        // 不是 SwapExecuted 事件，跳过
      }
    }

    return { amountOut, txHash: hash };
  }

  /**
   * 获取 1inch 报价
   */
  async get1inchQuote(params: {
    tokenIn: `0x${string}`;
    tokenOut: `0x${string}`;
    amountIn: bigint;
  }): Promise<Quote1inch> {
    if (!this.oneInchApiKey) {
      throw new Error('1inch API key not configured');
    }

    const chainId = CHAIN_IDS[this.chain.name as keyof typeof CHAIN_IDS] || this.chain.id;

    const url = new URL(`${ONEINCH_API_URL}/${chainId}/swap`);
    url.searchParams.set('src', params.tokenIn);
    url.searchParams.set('dst', params.tokenOut);
    url.searchParams.set('amount', params.amountIn.toString());
    // from 使用 SwapRouter 地址，因为实际执行 swap 时：
    // 1. AgentAccount 先 approve tokenIn 给 SwapRouter
    // 2. SwapRouter 调用 transferFrom 把 tokenIn 转到自己
    // 3. SwapRouter 再调用 1inch 执行实际交换
    // 所以 1inch 看到的 from 是 SwapRouter 合约地址
    url.searchParams.set('from', this.addresses.SwapRouter);
    url.searchParams.set('slippage', '1');
    url.searchParams.set('disableEstimate', 'true');

    const response = await fetch(url.toString(), {
      headers: {
        'Authorization': `Bearer ${this.oneInchApiKey}`,
      },
    });

    if (!response.ok) {
      throw new Error(`1inch API error: ${response.statusText}`);
    }

    const data = await response.json();

    return {
      amountOut: BigInt(data.dstAmount),
      routerData: data.tx.data as `0x${string}`,
    };
  }

  // ============ 策略 ============

  /**
   * 创建策略
   */
  async createStrategy(params: CreateStrategyParams): Promise<{ strategyId: bigint; txHash: `0x${string}` }> {
    this.requireWallet();

    const strategyTypeMap: Record<string, StrategyType> = {
      'LIMIT_ORDER': StrategyType.LIMIT_ORDER,
      'DCA': StrategyType.DCA,
      'TAKE_PROFIT': StrategyType.TAKE_PROFIT,
      'STOP_LOSS': StrategyType.STOP_LOSS,
    };

    const hash = await this.walletClient!.writeContract({
      address: this.addresses.StrategyEngine,
      abi: STRATEGY_ENGINE_ABI,
      functionName: 'createStrategy',
      args: [
        strategyTypeMap[params.type],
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

    const receipt = await this.publicClient.waitForTransactionReceipt({ hash });

    // 从事件中提取 strategyId
    const logs = receipt.logs;
    const strategyId = logs[0]?.topics[1] ? BigInt(logs[0].topics[1]) : BigInt(0);

    return { strategyId, txHash: hash };
  }

  /**
   * 取消策略
   */
  async cancelStrategy(strategyId: bigint): Promise<TransactionResult> {
    this.requireWallet();

    const hash = await this.walletClient!.writeContract({
      address: this.addresses.StrategyEngine,
      abi: STRATEGY_ENGINE_ABI,
      functionName: 'cancelStrategy',
      args: [strategyId],
    });

    await this.publicClient.waitForTransactionReceipt({ hash });

    return { txHash: hash };
  }

  /**
   * 获取策略信息
   */
  async getStrategy(strategyId: bigint): Promise<Strategy> {
    const result = await this.publicClient.readContract({
      address: this.addresses.StrategyEngine,
      abi: STRATEGY_ENGINE_ABI,
      functionName: 'getStrategy',
      args: [strategyId],
    }) as any;

    return {
      strategyType: result.strategyType,
      agentAccountAddress: result.agentAccountAddress,
      agentTokenId: result.agentTokenId,
      tokenIn: result.tokenIn,
      tokenOut: result.tokenOut,
      amountIn: result.amountIn,
      targetPrice: result.targetPrice,
      interval: result.interval,
      lastExecuted: result.lastExecuted,
      maxExecutions: result.maxExecutions,
      executionCount: result.executionCount,
      slippageBps: result.slippageBps,
      isActive: result.isActive,
      creator: result.creator,
    };
  }

  /**
   * 获取用户的策略列表
   */
  async getUserStrategies(address: `0x${string}`): Promise<bigint[]> {
    return this.publicClient.readContract({
      address: this.addresses.StrategyEngine,
      abi: STRATEGY_ENGINE_ABI,
      functionName: 'getUserStrategies',
      args: [address],
    }) as Promise<bigint[]>;
  }

  // ============ 信誉 ============

  /**
   * 获取信誉分
   */
  async getReputation(tokenId: bigint): Promise<number> {
    const result = await this.publicClient.readContract({
      address: this.addresses.AgentRank,
      abi: AGENT_RANK_ABI,
      functionName: 'getReputation',
      args: [tokenId],
    }) as bigint;

    return Number(result);
  }

  /**
   * 获取信誉数据
   */
  async getReputationData(tokenId: bigint): Promise<ReputationData> {
    const result = await this.publicClient.readContract({
      address: this.addresses.AgentRank,
      abi: AGENT_RANK_ABI,
      functionName: 'getReputationData',
      args: [tokenId],
    }) as any;

    return {
      score: BigInt(0), // 需要单独计算
      totalTrades: result.totalTrades,
      successfulTrades: result.successfulTrades,
      reviewCount: result.reviewCount,
      totalReviewScore: result.totalReviewScore,
    };
  }

  /**
   * 提交评价
   */
  async submitReview(
    tokenId: bigint,
    score: number,
    comment: string
  ): Promise<TransactionResult> {
    this.requireWallet();

    if (score < 1 || score > 5) {
      throw new Error('Score must be between 1 and 5');
    }

    const hash = await this.walletClient!.writeContract({
      address: this.addresses.AgentRank,
      abi: AGENT_RANK_ABI,
      functionName: 'submitReview',
      args: [tokenId, score, comment],
    });

    await this.publicClient.waitForTransactionReceipt({ hash });

    return { txHash: hash };
  }

  // ============ 工具函数 ============

  /**
   * Approve token
   */
  async approveToken(
    token: `0x${string}`,
    spender: `0x${string}`,
    amount: bigint
  ): Promise<TransactionResult> {
    this.requireWallet();

    const hash = await this.walletClient!.writeContract({
      address: token,
      abi: ERC20_ABI,
      functionName: 'approve',
      args: [spender, amount],
    });

    await this.publicClient.waitForTransactionReceipt({ hash });

    return { txHash: hash };
  }

  /**
   * 获取 token 余额
   */
  async getTokenBalance(token: `0x${string}`, address: `0x${string}`): Promise<bigint> {
    return this.publicClient.readContract({
      address: token,
      abi: ERC20_ABI,
      functionName: 'balanceOf',
      args: [address],
    }) as Promise<bigint>;
  }

  /**
   * 获取 public client
   */
  getPublicClient(): PublicClient {
    return this.publicClient;
  }

  /**
   * 获取 wallet client
   */
  getWalletClient(): WalletClient | null {
    return this.walletClient;
  }

  /**
   * 获取合约地址
   */
  getAddresses() {
    return this.addresses;
  }

  // ============ 私有方法 ============

  private getChain(chainName: string): Chain {
    switch (chainName) {
      case 'base':
        return base;
      case 'base-sepolia':
        return baseSepolia;
      case 'bsc':
        return bsc;
      case 'bsc-testnet':
        return bscTestnet;
      default:
        throw new Error(`Unsupported chain: ${chainName}`);
    }
  }

  private requireWallet(): void {
    if (!this.walletClient) {
      throw new Error('Wallet not configured. Please provide privateKey in config.');
    }
  }
}
