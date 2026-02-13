import { getDefaultConfig, connectorsForWallets } from '@rainbow-me/rainbowkit';
import {
  metaMaskWallet,
  okxWallet,
  coinbaseWallet,
  walletConnectWallet,
  injectedWallet,
  rainbowWallet,
} from '@rainbow-me/rainbowkit/wallets';
import { base, bsc } from 'wagmi/chains';
import { createConfig, http } from 'wagmi';

// WalletConnect Project ID
// 获取方式: https://cloud.walletconnect.com
const projectId = process.env.NEXT_PUBLIC_WALLET_CONNECT_PROJECT_ID || 'demo';

// 配置钱包连接器 - 显式支持 OKX 和常用钱包
const connectors = connectorsForWallets(
  [
    {
      groupName: '推荐',
      wallets: [
        metaMaskWallet,
        okxWallet,
        coinbaseWallet,
        walletConnectWallet,
      ],
    },
    {
      groupName: '更多',
      wallets: [
        rainbowWallet,
        injectedWallet,
      ],
    },
  ],
  {
    appName: 'AgentSwap',
    projectId,
  }
);

// 支持的链 - 仅主网
const chains = [base, bsc] as const;

// 创建 Wagmi 配置
export const config = createConfig({
  connectors,
  chains,
  transports: {
    [base.id]: http(),
    [bsc.id]: http(),
  },
  ssr: true,
});

// 合约地址配置 - 仅主网
export const CONTRACT_ADDRESSES = {
  'base': {
    AgentRegistry: '0xb633e87A9FA08b33103E3A595053C635F59AFa52' as `0x${string}`,
    AgentRank: '0xECb40E985c45b3f778562DD2960bD79d388ae8d0' as `0x${string}`,
    AgentAccountFactory: '0x24C390900Ca0816026e60719dA06cE96B7cD6CB4' as `0x${string}`,
    SwapRouter: '0x0A83C23363549A2D4a6d3523906Cc7d33d8c9DcE' as `0x${string}`,
    StrategyEngine: '0x5Ed351b8312570ED482fC2f328156CA69694128E' as `0x${string}`,
    AgentSwapFactory: '0xccC4C8e126f8283353C5f18e80cB48958563963E' as `0x${string}`,
  },
  'bsc': {
    AgentRegistry: '0x2C823AB65629701610Ad8abe2F8990b62dAc4048' as `0x${string}`,
    AgentRank: '0xFed72fb6d6A6C6f487524E17e77c51FEF3fA3cf0' as `0x${string}`,
    AgentAccountFactory: '0xd6b717300551994cbfbf57038d2eB0363dDEd674' as `0x${string}`,
    SwapRouter: '0xCd03EFCFF4d2985afB876aBE964725Ecc8a8BA33' as `0x${string}`,
    StrategyEngine: '0x3320C1B2dC1c2EC6Ff42F223C68E958156F1Ab91' as `0x${string}`,
    AgentSwapFactory: '0x072F101A8CB144726204cc6bdA55AE6C7443EE25' as `0x${string}`,
  },
} as const;

// GraphQL 端点 - 主网
export const SUBGRAPH_URLS = {
  'base': 'https://api.studio.thegraph.com/query/1741759/agentswap-base/v0.0.1',
  'bsc': 'https://api.studio.thegraph.com/query/1741759/agentswap-bsc/v0.0.1',
} as const;
