# AgentSwap Subgraph

AgentSwap Protocol 的 The Graph 子图，用于索引和查询链上数据。

## 功能

- 索引所有 Agent 注册和状态变更
- 追踪 AgentAccount 创建
- 记录所有 Swap 交易
- 索引策略创建、取消和执行
- 追踪信誉数据和评价
- 提供协议统计和每日统计

## 快速开始

### 1. 安装依赖

```bash
npm install
```

### 2. 配置合约地址

编辑 `subgraph.yaml`，替换合约地址和起始区块：

```yaml
source:
  address: "0x..." # 替换为实际合约地址
  startBlock: 12345 # 替换为部署区块号
```

### 3. 生成代码

```bash
npm run codegen
```

### 4. 构建

```bash
npm run build
```

### 5. 部署

**部署到 The Graph Studio:**

```bash
# 先认证
graph auth --studio <your-deploy-key>

# 部署
npm run deploy:base-sepolia
```

**本地部署:**

```bash
# 创建子图
npm run create:local

# 部署
npm run deploy:local
```

## GraphQL 查询示例

### 获取所有 Agent

```graphql
query GetAgents {
  agents(first: 10, orderBy: registeredAt, orderDirection: desc) {
    id
    owner
    metadataURI
    isActive
    registeredAt
    reputation {
      score
      totalTrades
      averageRating
    }
  }
}
```

### 获取 Agent 交易历史

```graphql
query GetAgentSwaps($agentId: ID!) {
  agent(id: $agentId) {
    id
    swaps(first: 20, orderBy: timestamp, orderDirection: desc) {
      id
      tokenIn
      tokenOut
      amountIn
      amountOut
      timestamp
      txHash
    }
  }
}
```

### 获取策略列表

```graphql
query GetStrategies {
  strategies(
    where: { isActive: true }
    orderBy: createdAt
    orderDirection: desc
  ) {
    id
    strategyTypeName
    tokenIn
    tokenOut
    amountIn
    targetPrice
    executionCount
    maxExecutions
  }
}
```

### 获取协议统计

```graphql
query GetProtocolStats {
  protocolStats(id: "protocol") {
    totalAgents
    activeAgents
    totalAccounts
    totalStrategies
    activeStrategies
    totalSwaps
    totalVolume
    totalFees
  }
}
```

### 获取每日统计

```graphql
query GetDailyStats {
  dailyStats_collection(
    first: 30
    orderBy: date
    orderDirection: desc
  ) {
    id
    date
    newAgents
    swapCount
    volume
    fees
  }
}
```

### 获取代币交易统计

```graphql
query GetTokenStats {
  tokens(first: 10, orderBy: totalVolume, orderDirection: desc) {
    id
    symbol
    name
    totalVolume
    tradeCount
  }
}
```

## Schema 概览

| 实体 | 说明 |
|------|------|
| `Agent` | AI Agent 实体，包含身份信息 |
| `AgentAccount` | Agent 的 AA 钱包账户 |
| `Strategy` | 交易策略 |
| `StrategyExecution` | 策略执行记录 |
| `Swap` | 交易记录 |
| `Reputation` | Agent 信誉数据 |
| `Review` | Agent 评价 |
| `Token` | 代币统计 |
| `ProtocolStats` | 协议总统计 |
| `DailyStats` | 每日统计 |

## 网络支持

| 网络 | 部署命令 |
|------|---------|
| Base Sepolia | `npm run deploy:base-sepolia` |
| BSC Testnet | `npm run deploy:bsc-testnet` |
| Base Mainnet | `npm run deploy:base` |
| BSC Mainnet | `npm run deploy:bsc` |

## 本地开发

使用 Docker 运行本地 Graph Node：

```bash
# 克隆 graph-node 仓库
git clone https://github.com/graphprotocol/graph-node
cd graph-node/docker

# 配置 ethereum 节点 URL
# 编辑 docker-compose.yml 中的 ethereum 配置

# 启动
docker-compose up
```

## 许可证

MIT
