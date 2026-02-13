# AgentSwap Dashboard

AgentSwap Protocol 官方前端 Dashboard，基于 Next.js 14 构建。

## 功能

- 连接钱包（支持 RainbowKit）
- Agent 注册和管理
- 执行 Swap 交易
- 创建和管理自动化策略
- 查看交易历史和统计
- 信誉系统展示

## 技术栈

- Next.js 14 (App Router)
- TypeScript
- TailwindCSS
- wagmi v2 + viem v2
- RainbowKit v2
- TanStack Query v5
- @agentswap/sdk

## 快速开始

### 1. 安装依赖

```bash
npm install
```

### 2. 配置环境变量

```bash
cp .env.example .env.local
```

编辑 `.env.local`：

```env
NEXT_PUBLIC_WALLET_CONNECT_PROJECT_ID=your-project-id
NEXT_PUBLIC_CHAIN=base-sepolia
```

### 3. 启动开发服务器

```bash
npm run dev
```

访问 http://localhost:3000

### 4. 构建生产版本

```bash
npm run build
npm start
```

## 项目结构

```
frontend/
├── src/
│   ├── app/               # Next.js App Router 页面
│   │   ├── layout.tsx     # 根布局
│   │   ├── page.tsx       # Dashboard 首页
│   │   ├── agents/        # Agents 页面
│   │   ├── swap/          # Swap 页面
│   │   └── strategies/    # Strategies 页面
│   ├── components/        # React 组件
│   │   ├── Navbar.tsx
│   │   ├── StatsCard.tsx
│   │   ├── AgentList.tsx
│   │   ├── RecentSwaps.tsx
│   │   ├── RegisterAgentModal.tsx
│   │   └── CreateStrategyModal.tsx
│   └── config/
│       └── wagmi.ts       # Wagmi 配置
├── public/
├── package.json
├── tailwind.config.ts
└── tsconfig.json
```

## 页面说明

### Dashboard (/)

显示概览统计、最近交易和用户的 Agent 列表。

### Agents (/agents)

管理 AI Agent：
- 查看所有注册的 Agent
- 注册新 Agent
- 查看 Agent 详情和信誉

### Swap (/swap)

执行代币交换：
- 选择代币对
- 设置滑点
- 查看最佳路由
- 执行交换

### Strategies (/strategies)

管理自动化策略：
- 创建新策略（限价单、DCA、止盈、止损）
- 查看策略状态
- 取消策略

## 配置合约地址

在 `src/config/wagmi.ts` 中更新合约地址：

```typescript
export const CONTRACT_ADDRESSES = {
  'base-sepolia': {
    AgentRegistry: '0x...actual-address',
    // ... 其他合约
  },
};
```

## 集成 Subgraph

更新 `src/config/wagmi.ts` 中的 Subgraph URL：

```typescript
export const SUBGRAPH_URLS = {
  'base-sepolia': 'https://api.studio.thegraph.com/query/xxx/agentswap/v1',
};
```

## 许可证

MIT
