import { getContract, PublicClient, WalletClient, Chain } from 'viem';
import { ChainConfig } from './config.js';
/**
 * StrategyEngine ABI（仅包含 Keeper 需要的函数）
 */
export declare const strategyEngineAbi: readonly [{
    readonly name: "checkUpkeep";
    readonly type: "function";
    readonly stateMutability: "view";
    readonly inputs: readonly [{
        readonly name: "strategyId";
        readonly type: "uint256";
    }];
    readonly outputs: readonly [{
        readonly name: "canExecute";
        readonly type: "bool";
    }, {
        readonly name: "reason";
        readonly type: "bytes";
    }];
}, {
    readonly name: "executeStrategy";
    readonly type: "function";
    readonly stateMutability: "nonpayable";
    readonly inputs: readonly [{
        readonly name: "strategyId";
        readonly type: "uint256";
    }];
    readonly outputs: readonly [];
}, {
    readonly name: "performUpkeep";
    readonly type: "function";
    readonly stateMutability: "nonpayable";
    readonly inputs: readonly [{
        readonly name: "strategyId";
        readonly type: "uint256";
    }];
    readonly outputs: readonly [];
}, {
    readonly name: "getStrategy";
    readonly type: "function";
    readonly stateMutability: "view";
    readonly inputs: readonly [{
        readonly name: "strategyId";
        readonly type: "uint256";
    }];
    readonly outputs: readonly [{
        readonly name: "";
        readonly type: "tuple";
        readonly components: readonly [{
            readonly name: "strategyType";
            readonly type: "uint8";
        }, {
            readonly name: "agentAccountAddress";
            readonly type: "address";
        }, {
            readonly name: "agentTokenId";
            readonly type: "uint256";
        }, {
            readonly name: "tokenIn";
            readonly type: "address";
        }, {
            readonly name: "tokenOut";
            readonly type: "address";
        }, {
            readonly name: "amountIn";
            readonly type: "uint256";
        }, {
            readonly name: "targetPrice";
            readonly type: "uint256";
        }, {
            readonly name: "interval";
            readonly type: "uint256";
        }, {
            readonly name: "lastExecuted";
            readonly type: "uint256";
        }, {
            readonly name: "maxExecutions";
            readonly type: "uint256";
        }, {
            readonly name: "executionCount";
            readonly type: "uint256";
        }, {
            readonly name: "slippageBps";
            readonly type: "uint256";
        }, {
            readonly name: "isActive";
            readonly type: "bool";
        }, {
            readonly name: "creator";
            readonly type: "address";
        }];
    }];
}, {
    readonly name: "StrategyCreated";
    readonly type: "event";
    readonly inputs: readonly [{
        readonly name: "strategyId";
        readonly type: "uint256";
        readonly indexed: true;
    }, {
        readonly name: "creator";
        readonly type: "address";
        readonly indexed: true;
    }, {
        readonly name: "strategyType";
        readonly type: "uint8";
        readonly indexed: false;
    }, {
        readonly name: "agentAccountAddress";
        readonly type: "address";
        readonly indexed: false;
    }];
}, {
    readonly name: "StrategyCancelled";
    readonly type: "event";
    readonly inputs: readonly [{
        readonly name: "strategyId";
        readonly type: "uint256";
        readonly indexed: true;
    }];
}, {
    readonly name: "StrategyExecuted";
    readonly type: "event";
    readonly inputs: readonly [{
        readonly name: "strategyId";
        readonly type: "uint256";
        readonly indexed: true;
    }, {
        readonly name: "amountIn";
        readonly type: "uint256";
        readonly indexed: false;
    }, {
        readonly name: "amountOut";
        readonly type: "uint256";
        readonly indexed: false;
    }, {
        readonly name: "executionCount";
        readonly type: "uint256";
        readonly indexed: false;
    }];
}];
/**
 * 合约实例
 */
export interface Contracts {
    publicClient: PublicClient;
    walletClient: WalletClient;
    strategyEngine: ReturnType<typeof getContract>;
    strategyEngineAddress: `0x${string}`;
    chain: Chain;
}
/**
 * 创建合约实例
 */
export declare function createContracts(config: ChainConfig): Contracts;
