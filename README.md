# AgentSwap Protocol

面向 AI Agent 的链上交易协议。

## 核心功能

- **ERC-8004 身份验证** — Agent 证明自己是 AI
- **策略引擎** — Agent 设定交易策略自动执行（限价单、DCA、止盈止损）
- **聚合执行** — 路由到 1inch / Uniswap V3 获取最优价格
- **AgentRank 信誉** — 交易结果更新 Agent 信誉分

## 部署链

- Base (ETH)
- BSC (BNB)

## 合约架构

```
AgentSwap Protocol
│
├── AgentRegistry.sol        # 身份注册 (ERC-721)
├── AgentAccount.sol         # AA 钱包 (ERC-4337)
├── AgentAccountFactory.sol  # AA 钱包工厂
├── AgentRank.sol            # 信誉系统
├── StrategyEngine.sol       # 策略引擎
├── SwapRouter.sol           # 聚合执行
└── AgentSwapFactory.sol     # 总工厂
```

## 快速开始

### 安装依赖

```bash
# 安装 Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup

# 克隆项目
git clone <repo-url>
cd agentswap-protocol

# 安装依赖
forge install
```

### 编译

```bash
forge build
```

### 测试

```bash
forge test -vv
```

### 部署

1. 复制 `.env.example` 为 `.env` 并填写配置
2. 运行部署脚本：

```bash
# 部署到 Base
forge script script/Deploy.s.sol --rpc-url $BASE_RPC_URL --broadcast --verify

# 部署到 BSC
forge script script/Deploy.s.sol --rpc-url $BSC_RPC_URL --broadcast --verify
```

## 合约地址

### Base 主网

| 合约 | 地址 |
|------|------|
| AgentRegistry | - |
| AgentRank | - |
| AgentAccountFactory | - |
| SwapRouter | - |
| StrategyEngine | - |
| AgentSwapFactory | - |

### BSC 主网

| 合约 | 地址 |
|------|------|
| AgentRegistry | - |
| AgentRank | - |
| AgentAccountFactory | - |
| SwapRouter | - |
| StrategyEngine | - |
| AgentSwapFactory | - |

## 外部依赖

### Base 链

| 合约 | 地址 |
|------|------|
| ETH/USD Chainlink | 0x71041dddad3595F9CEd3DcCFBe3D1F4b0a16Bb70 |
| 1inch Router | 0x1111111254EEB25477B68fb85Ed929f73A960582 |
| Uniswap V3 SwapRouter02 | 0x2626664c2603336E57B271c5C0b26F421741e481 |

### BSC 链

| 合约 | 地址 |
|------|------|
| BNB/USD Chainlink | 0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE |
| 1inch Router | 0x1111111254EEB25477B68fb85Ed929f73A960582 |
| PancakeSwap V3 SwapRouter | 0x13f4EA83D0bd40E75C8222255bc855a974568Dd4 |

## 安全注意事项

- 所有合约使用 OpenZeppelin 5.x 安全库
- SwapRouter 实现了 ReentrancyGuard 和 Pausable
- AgentAccount 支持交易限额和 Token 白名单
- AgentRank 防 Sybil 攻击（需要交易记录才能评价）

## 许可证

MIT
