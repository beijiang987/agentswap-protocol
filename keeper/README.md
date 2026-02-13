# AgentSwap Keeper Bot

自动执行 AgentSwap 协议中到期策略的 Keeper Bot。

## 功能

- 轮询 StrategyEngine 合约中的活跃策略
- 检查策略是否可执行（checkUpkeep）
- 自动执行到期策略（executeStrategy）
- 监听链上事件，动态更新策略列表
- Gas 价格控制，避免高峰期执行
- 失败重试和告警机制

## 技术栈

- TypeScript
- viem v2 (以太坊交互)
- PM2 (进程管理)
- Node.js 20+

## 快速开始

### 1. 安装依赖

```bash
npm install
```

### 2. 配置环境变量

```bash
cp .env.example .env
```

编辑 `.env` 文件，填入合约地址和私钥：

```env
# Base Sepolia
BASE_STRATEGY_ENGINE=0x...
BASE_PRIVATE_KEY=0x...

# 或 BSC Testnet
BSC_STRATEGY_ENGINE=0x...
BSC_PRIVATE_KEY=0x...
```

### 3. 编译

```bash
npm run build
```

### 4. 运行

**开发模式（单次运行）：**
```bash
CHAIN=base-sepolia npm run dev
```

**生产模式（使用 PM2）：**
```bash
# 安装 PM2
npm install -g pm2

# 启动所有 Keeper
pm2 start ecosystem.config.js

# 只启动 Base Keeper
pm2 start ecosystem.config.js --only keeper-base

# 查看日志
pm2 logs keeper-base

# 监控
pm2 monit

# 停止
pm2 stop all

# 重启
pm2 restart all
```

## 配置说明

### 环境变量

| 变量 | 说明 | 默认值 |
|------|------|--------|
| `CHAIN` | 链名称 (base-sepolia, bsc-testnet, base, bsc) | base-sepolia |
| `BASE_RPC_URL` | Base RPC URL | https://sepolia.base.org |
| `BASE_STRATEGY_ENGINE` | Base StrategyEngine 合约地址 | - |
| `BASE_PRIVATE_KEY` | Base 链私钥 | - |
| `BSC_RPC_URL` | BSC RPC URL | https://data-seed-prebsc-1-s1.binance.org:8545 |
| `BSC_STRATEGY_ENGINE` | BSC StrategyEngine 合约地址 | - |
| `BSC_PRIVATE_KEY` | BSC 链私钥 | - |
| `PRIVATE_KEY` | 通用私钥（如果两链相同）| - |
| `POLL_INTERVAL_MS` | 轮询间隔（毫秒）| 15000 |
| `MAX_GAS_PRICE_GWEI` | 最大 Gas 价格（Gwei）| 50 |
| `MAX_RETRIES` | 执行失败最大重试次数 | 3 |
| `FAILURE_ALERT_THRESHOLD` | 连续失败告警阈值 | 10 |
| `WEBHOOK_URL` | 告警 Webhook URL | - |

## 架构

```
keeper/
├── src/
│   ├── index.ts       # 主入口
│   ├── config.ts      # 配置加载
│   ├── contracts.ts   # 合约 ABI 和实例
│   ├── keeper.ts      # Keeper 核心逻辑
│   ├── monitor.ts     # 策略监控
│   └── logger.ts      # 日志工具
├── ecosystem.config.js # PM2 配置
├── package.json
└── tsconfig.json
```

## 核心流程

1. **初始化**: 加载历史 StrategyCreated/StrategyCancelled 事件，构建活跃策略列表
2. **监听事件**: 实时监听新策略创建和取消事件
3. **轮询检查**: 每 15 秒批量调用 `checkUpkeep` 检查所有活跃策略
4. **执行策略**: 对可执行的策略调用 `executeStrategy`
5. **错误处理**: 失败重试、nonce 管理、告警机制

## 优化特性

- **批量查询**: 使用 multicall 批量检查策略，减少 RPC 调用
- **Gas 控制**: 跳过 Gas 价格过高的时段
- **Nonce 管理**: 本地维护 nonce，避免冲突
- **指数退避**: 失败后指数退避重试
- **事件驱动**: 监听链上事件，实时更新策略列表

## 安全注意事项

1. **私钥安全**: 不要将私钥提交到 Git，使用 `.env` 文件或环境变量
2. **资金隔离**: Keeper 钱包只需保留少量 Gas 费用
3. **权限最小化**: Keeper 地址只需要 StrategyEngine 的 keeper 权限
4. **监控告警**: 配置 Webhook 接收异常告警

## 许可证

MIT
