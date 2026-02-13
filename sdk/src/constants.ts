import { SupportedChain } from './types.js';

/**
 * 链 ID 映射
 */
export const CHAIN_IDS: Record<SupportedChain, number> = {
  'base': 8453,
  'base-sepolia': 84532,
  'bsc': 56,
  'bsc-testnet': 97,
};

/**
 * 默认 RPC URLs
 */
export const DEFAULT_RPC_URLS: Record<SupportedChain, string> = {
  'base': 'https://mainnet.base.org',
  'base-sepolia': 'https://sepolia.base.org',
  'bsc': 'https://bsc-dataseed1.binance.org',
  'bsc-testnet': 'https://data-seed-prebsc-1-s1.binance.org:8545',
};

/**
 * 合约地址（部署后填入）
 */
export const ADDRESSES: Record<SupportedChain, {
  AgentRegistry: `0x${string}`;
  AgentAccountFactory: `0x${string}`;
  AgentRank: `0x${string}`;
  StrategyEngine: `0x${string}`;
  SwapRouter: `0x${string}`;
  AgentSwapFactory: `0x${string}`;
}> = {
  'base-sepolia': {
    AgentRegistry: '0x8206BD16d377311b439f54Ce761e9FeF04Fe3e26',
    AgentAccountFactory: '0xEC81e617449409d9Ed763C2Fc0d76a071f40C95F',
    AgentRank: '0x7C1020fC5Ba2EebFe7cb5A386a3d0Cd48c824F99',
    StrategyEngine: '0xD8dE5e1883eD685374F12A7c3f80975cCc9c6591',
    SwapRouter: '0xF8541220e6E84e94f5a90cd5bE1aC5FcB5928B43',
    AgentSwapFactory: '0x980320a620e85EA8044F29b584cA720BF7d13623',
  },
  'bsc-testnet': {
    AgentRegistry: '0x28e6fc53698Ba883b45353154A30c404199527ef',
    AgentAccountFactory: '0xD3dF615129D640Af34Be9BDDa260d13aaB04d7a4',
    AgentRank: '0xB0f919efaFc09c4BDC529eD5F1Ffb8655405C595',
    StrategyEngine: '0x209619d91dCE5E9046295832D210D712aF011C19',
    SwapRouter: '0xc834c1FF82653E8f5625d56d618E690DeD5d7A1a',
    AgentSwapFactory: '0x4305662Ace3C65c63e495D3a2a14db8985C3e03C',
  },
  'base': {
    AgentRegistry: '0xb633e87A9FA08b33103E3A595053C635F59AFa52',
    AgentAccountFactory: '0x24C390900Ca0816026e60719dA06cE96B7cD6CB4',
    AgentRank: '0xECb40E985c45b3f778562DD2960bD79d388ae8d0',
    StrategyEngine: '0x5Ed351b8312570ED482fC2f328156CA69694128E',
    SwapRouter: '0x0A83C23363549A2D4a6d3523906Cc7d33d8c9DcE',
    AgentSwapFactory: '0xccC4C8e126f8283353C5f18e80cB48958563963E',
  },
  'bsc': {
    AgentRegistry: '0x2C823AB65629701610Ad8abe2F8990b62dAc4048',
    AgentAccountFactory: '0xd6b717300551994cbfbf57038d2eB0363dDEd674',
    AgentRank: '0xFed72fb6d6A6C6f487524E17e77c51FEF3fA3cf0',
    StrategyEngine: '0x3320C1B2dC1c2EC6Ff42F223C68E958156F1Ab91',
    SwapRouter: '0xCd03EFCFF4d2985afB876aBE964725Ecc8a8BA33',
    AgentSwapFactory: '0x072F101A8CB144726204cc6bdA55AE6C7443EE25',
  },
};

/**
 * 1inch API 端点
 */
export const ONEINCH_API_URL = 'https://api.1inch.dev/swap/v6.0';

/**
 * AgentRegistry ABI
 */
export const AGENT_REGISTRY_ABI = [
  {
    name: 'registerAgent',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [{ name: 'metadataURI', type: 'string' }],
    outputs: [{ name: 'tokenId', type: 'uint256' }],
  },
  {
    name: 'getAgentInfo',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'tokenId', type: 'uint256' }],
    outputs: [
      {
        name: '',
        type: 'tuple',
        components: [
          { name: 'owner', type: 'address' },
          { name: 'metadataURI', type: 'string' },
          { name: 'registeredAt', type: 'uint256' },
          { name: 'isActive', type: 'bool' },
        ],
      },
    ],
  },
  {
    name: 'isRegisteredAgent',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'tokenId', type: 'uint256' }],
    outputs: [{ name: '', type: 'bool' }],
  },
  {
    name: 'deactivateAgent',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [{ name: 'tokenId', type: 'uint256' }],
    outputs: [],
  },
  {
    name: 'reactivateAgent',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [{ name: 'tokenId', type: 'uint256' }],
    outputs: [],
  },
  {
    name: 'totalAgents',
    type: 'function',
    stateMutability: 'view',
    inputs: [],
    outputs: [{ name: '', type: 'uint256' }],
  },
] as const;

/**
 * AgentAccountFactory ABI
 */
export const AGENT_ACCOUNT_FACTORY_ABI = [
  {
    name: 'createAccount',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: '_owner', type: 'address' },
      { name: '_agent', type: 'address' },
      { name: '_agentTokenId', type: 'uint256' },
      { name: '_perTxLimit', type: 'uint256' },
      { name: '_dailyLimit', type: 'uint256' },
      { name: '_tokenWhitelist', type: 'address[]' },
      { name: '_additionalAgents', type: 'address[]' },
    ],
    outputs: [{ name: 'account', type: 'address' }],
  },
  {
    name: 'getAccountByAgent',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: '_agentTokenId', type: 'uint256' }],
    outputs: [{ name: '', type: 'address' }],
  },
  {
    name: 'predictAccountAddress',
    type: 'function',
    stateMutability: 'view',
    inputs: [
      { name: '_owner', type: 'address' },
      { name: '_agentTokenId', type: 'uint256' },
      { name: 'nonce', type: 'uint256' },
    ],
    outputs: [{ name: '', type: 'address' }],
  },
  {
    name: 'totalAccounts',
    type: 'function',
    stateMutability: 'view',
    inputs: [],
    outputs: [{ name: '', type: 'uint256' }],
  },
] as const;

/**
 * SwapRouter ABI
 */
export const SWAP_ROUTER_ABI = [
  {
    name: 'swap',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      {
        name: 'params',
        type: 'tuple',
        components: [
          { name: 'agentAccount', type: 'address' },
          { name: 'agentTokenId', type: 'uint256' },
          { name: 'tokenIn', type: 'address' },
          { name: 'tokenOut', type: 'address' },
          { name: 'amountIn', type: 'uint256' },
          { name: 'minAmountOut', type: 'uint256' },
          { name: 'routerType', type: 'uint8' },
          { name: 'feeTier', type: 'uint24' },
          { name: 'routerData', type: 'bytes' },
        ],
      },
    ],
    outputs: [{ name: 'amountOut', type: 'uint256' }],
  },
  {
    name: 'feeRate',
    type: 'function',
    stateMutability: 'view',
    inputs: [],
    outputs: [{ name: '', type: 'uint256' }],
  },
  {
    name: 'feeCollector',
    type: 'function',
    stateMutability: 'view',
    inputs: [],
    outputs: [{ name: '', type: 'address' }],
  },
  {
    name: 'SwapExecuted',
    type: 'event',
    inputs: [
      { name: 'agentTokenId', type: 'uint256', indexed: true },
      { name: 'tokenIn', type: 'address', indexed: true },
      { name: 'tokenOut', type: 'address', indexed: true },
      { name: 'amountIn', type: 'uint256', indexed: false },
      { name: 'amountOut', type: 'uint256', indexed: false },
      { name: 'routerType', type: 'uint8', indexed: false },
      { name: 'fee', type: 'uint256', indexed: false },
    ],
  },
] as const;

/**
 * StrategyEngine ABI
 */
export const STRATEGY_ENGINE_ABI = [
  {
    name: 'createStrategy',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: 'strategyType', type: 'uint8' },
      { name: 'agentAccountAddress', type: 'address' },
      { name: 'agentTokenId', type: 'uint256' },
      { name: 'tokenIn', type: 'address' },
      { name: 'tokenOut', type: 'address' },
      { name: 'amountIn', type: 'uint256' },
      { name: 'targetPrice', type: 'uint256' },
      { name: 'interval', type: 'uint256' },
      { name: 'maxExecutions', type: 'uint256' },
      { name: 'slippageBps', type: 'uint256' },
    ],
    outputs: [{ name: 'strategyId', type: 'uint256' }],
  },
  {
    name: 'cancelStrategy',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [{ name: 'strategyId', type: 'uint256' }],
    outputs: [],
  },
  {
    name: 'getStrategy',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'strategyId', type: 'uint256' }],
    outputs: [
      {
        name: '',
        type: 'tuple',
        components: [
          { name: 'strategyType', type: 'uint8' },
          { name: 'agentAccountAddress', type: 'address' },
          { name: 'agentTokenId', type: 'uint256' },
          { name: 'tokenIn', type: 'address' },
          { name: 'tokenOut', type: 'address' },
          { name: 'amountIn', type: 'uint256' },
          { name: 'targetPrice', type: 'uint256' },
          { name: 'interval', type: 'uint256' },
          { name: 'lastExecuted', type: 'uint256' },
          { name: 'maxExecutions', type: 'uint256' },
          { name: 'executionCount', type: 'uint256' },
          { name: 'slippageBps', type: 'uint256' },
          { name: 'isActive', type: 'bool' },
          { name: 'creator', type: 'address' },
        ],
      },
    ],
  },
  {
    name: 'getUserStrategies',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'user', type: 'address' }],
    outputs: [{ name: '', type: 'uint256[]' }],
  },
  {
    name: 'checkUpkeep',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'strategyId', type: 'uint256' }],
    outputs: [
      { name: 'canExecute', type: 'bool' },
      { name: 'reason', type: 'bytes' },
    ],
  },
] as const;

/**
 * AgentRank ABI
 */
export const AGENT_RANK_ABI = [
  {
    name: 'getReputation',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'agentTokenId', type: 'uint256' }],
    outputs: [{ name: '', type: 'uint256' }],
  },
  {
    name: 'getReputationData',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'agentTokenId', type: 'uint256' }],
    outputs: [
      {
        name: '',
        type: 'tuple',
        components: [
          { name: 'totalTrades', type: 'uint256' },
          { name: 'successfulTrades', type: 'uint256' },
          { name: 'totalVolume', type: 'uint256' },
          { name: 'reviewCount', type: 'uint256' },
          { name: 'totalReviewScore', type: 'uint256' },
        ],
      },
    ],
  },
  {
    name: 'submitReview',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: 'agentTokenId', type: 'uint256' },
      { name: 'score', type: 'uint8' },
      { name: 'comment', type: 'string' },
    ],
    outputs: [],
  },
  {
    name: 'getReviews',
    type: 'function',
    stateMutability: 'view',
    inputs: [
      { name: 'agentTokenId', type: 'uint256' },
      { name: 'offset', type: 'uint256' },
      { name: 'limit', type: 'uint256' },
    ],
    outputs: [
      {
        name: '',
        type: 'tuple[]',
        components: [
          { name: 'reviewer', type: 'address' },
          { name: 'score', type: 'uint8' },
          { name: 'comment', type: 'string' },
          { name: 'timestamp', type: 'uint256' },
        ],
      },
    ],
  },
] as const;

/**
 * AgentAccount ABI
 */
export const AGENT_ACCOUNT_ABI = [
  {
    name: 'execute',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: 'target', type: 'address' },
      { name: 'value', type: 'uint256' },
      { name: 'data', type: 'bytes' },
    ],
    outputs: [{ name: '', type: 'bytes' }],
  },
  {
    name: 'owner',
    type: 'function',
    stateMutability: 'view',
    inputs: [],
    outputs: [{ name: '', type: 'address' }],
  },
  {
    name: 'isAuthorizedAgent',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'agent', type: 'address' }],
    outputs: [{ name: '', type: 'bool' }],
  },
] as const;

/**
 * ERC20 ABI（用于 approve）
 */
export const ERC20_ABI = [
  {
    name: 'approve',
    type: 'function',
    stateMutability: 'nonpayable',
    inputs: [
      { name: 'spender', type: 'address' },
      { name: 'amount', type: 'uint256' },
    ],
    outputs: [{ name: '', type: 'bool' }],
  },
  {
    name: 'allowance',
    type: 'function',
    stateMutability: 'view',
    inputs: [
      { name: 'owner', type: 'address' },
      { name: 'spender', type: 'address' },
    ],
    outputs: [{ name: '', type: 'uint256' }],
  },
  {
    name: 'balanceOf',
    type: 'function',
    stateMutability: 'view',
    inputs: [{ name: 'account', type: 'address' }],
    outputs: [{ name: '', type: 'uint256' }],
  },
  {
    name: 'decimals',
    type: 'function',
    stateMutability: 'view',
    inputs: [],
    outputs: [{ name: '', type: 'uint8' }],
  },
] as const;
