"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.strategyEngineAbi = void 0;
exports.createContracts = createContracts;
const viem_1 = require("viem");
const accounts_1 = require("viem/accounts");
/**
 * StrategyEngine ABI（仅包含 Keeper 需要的函数）
 */
exports.strategyEngineAbi = [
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
    {
        name: 'executeStrategy',
        type: 'function',
        stateMutability: 'nonpayable',
        inputs: [{ name: 'strategyId', type: 'uint256' }],
        outputs: [],
    },
    {
        name: 'performUpkeep',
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
        name: 'StrategyCreated',
        type: 'event',
        inputs: [
            { name: 'strategyId', type: 'uint256', indexed: true },
            { name: 'creator', type: 'address', indexed: true },
            { name: 'strategyType', type: 'uint8', indexed: false },
            { name: 'agentAccountAddress', type: 'address', indexed: false },
        ],
    },
    {
        name: 'StrategyCancelled',
        type: 'event',
        inputs: [{ name: 'strategyId', type: 'uint256', indexed: true }],
    },
    {
        name: 'StrategyExecuted',
        type: 'event',
        inputs: [
            { name: 'strategyId', type: 'uint256', indexed: true },
            { name: 'amountIn', type: 'uint256', indexed: false },
            { name: 'amountOut', type: 'uint256', indexed: false },
            { name: 'executionCount', type: 'uint256', indexed: false },
        ],
    },
];
/**
 * 创建合约实例
 */
function createContracts(config) {
    const account = (0, accounts_1.privateKeyToAccount)(config.privateKey);
    const publicClient = (0, viem_1.createPublicClient)({
        chain: config.chain,
        transport: (0, viem_1.http)(config.rpcUrl),
    });
    const walletClient = (0, viem_1.createWalletClient)({
        account,
        chain: config.chain,
        transport: (0, viem_1.http)(config.rpcUrl),
    });
    const strategyEngine = (0, viem_1.getContract)({
        address: config.strategyEngine,
        abi: exports.strategyEngineAbi,
        client: { public: publicClient, wallet: walletClient },
    });
    return {
        publicClient,
        walletClient,
        strategyEngine,
        strategyEngineAddress: config.strategyEngine,
        chain: config.chain,
    };
}
