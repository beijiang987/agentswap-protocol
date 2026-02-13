'use client';

import { useState } from 'react';
import { useAccount } from 'wagmi';
import { CreateStrategyModal } from '@/components/CreateStrategyModal';

const strategyTypes = {
  LIMIT_ORDER: { name: 'Limit Order', color: 'blue' },
  DCA: { name: 'DCA', color: 'green' },
  TAKE_PROFIT: { name: 'Take Profit', color: 'purple' },
  STOP_LOSS: { name: 'Stop Loss', color: 'red' },
};

// TODO: 从合约/Subgraph 获取真实数据
const strategies: any[] = [];

export default function StrategiesPage() {
  const { isConnected } = useAccount();
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [filter, setFilter] = useState<'all' | 'active' | 'completed'>('all');

  const filteredStrategies = strategies.filter((s) => {
    if (filter === 'all') return true;
    return s.status === filter;
  });

  return (
    <div className="space-y-8">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-3xl font-bold text-gray-900 dark:text-white">
            Strategies
          </h1>
          <p className="mt-2 text-gray-600 dark:text-gray-400">
            Manage your automated trading strategies
          </p>
        </div>
        {isConnected && (
          <button
            onClick={() => setShowCreateModal(true)}
            className="btn-primary"
          >
            Create Strategy
          </button>
        )}
      </div>

      {/* Filters */}
      <div className="flex space-x-2">
        {(['all', 'active', 'completed'] as const).map((f) => (
          <button
            key={f}
            onClick={() => setFilter(f)}
            className={`px-4 py-2 rounded-lg text-sm font-medium transition-colors ${
              filter === f
                ? 'bg-primary-600 text-white'
                : 'bg-gray-200 dark:bg-gray-700 text-gray-700 dark:text-gray-300 hover:bg-gray-300 dark:hover:bg-gray-600'
            }`}
          >
            {f.charAt(0).toUpperCase() + f.slice(1)}
          </button>
        ))}
      </div>

      {/* Strategies List */}
      {isConnected ? (
        filteredStrategies.length > 0 ? (
          <div className="space-y-4">
            {filteredStrategies.map((strategy) => (
              <StrategyCard key={strategy.id} strategy={strategy} />
            ))}
          </div>
        ) : (
          <div className="card text-center py-16">
            <svg
              className="w-20 h-20 text-gray-300 dark:text-gray-600 mx-auto mb-6"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                strokeLinecap="round"
                strokeLinejoin="round"
                strokeWidth={1.5}
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              />
            </svg>
            <p className="text-xl text-gray-600 dark:text-gray-300 mb-2">
              No strategies created yet
            </p>
            <p className="text-gray-500 dark:text-gray-400 mb-8">
              Create your first trading strategy
            </p>
            <button
              onClick={() => setShowCreateModal(true)}
              className="inline-flex items-center px-6 py-3 bg-blue-600 hover:bg-blue-700 text-white font-semibold rounded-lg transition-colors shadow-lg hover:shadow-xl"
            >
              <svg
                className="w-5 h-5 mr-2"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  strokeWidth={2}
                  d="M12 6v6m0 0v6m0-6h6m-6 0H6"
                />
              </svg>
              Create Strategy
            </button>
          </div>
        )
      ) : (
        <div className="card text-center py-12">
          <p className="text-gray-500 dark:text-gray-400">
            Connect your wallet to view and manage strategies
          </p>
        </div>
      )}

      {/* Create Modal */}
      {showCreateModal && (
        <CreateStrategyModal onClose={() => setShowCreateModal(false)} />
      )}
    </div>
  );
}

interface Strategy {
  id: string;
  type: string;
  tokenIn: string;
  tokenOut: string;
  amountIn: string;
  targetPrice?: string;
  interval?: string;
  status: string;
  executionCount: number;
  maxExecutions: number;
  createdAt: string;
}

interface StrategyCardProps {
  strategy: Strategy;
}

function StrategyCard({ strategy }: StrategyCardProps) {
  const typeInfo = strategyTypes[strategy.type as keyof typeof strategyTypes];

  return (
    <div className="card">
      <div className="flex items-start justify-between">
        <div className="flex items-center space-x-4">
          <span
            className={`px-3 py-1 text-sm font-medium rounded-full bg-${typeInfo.color}-100 text-${typeInfo.color}-800 dark:bg-${typeInfo.color}-900 dark:text-${typeInfo.color}-200`}
          >
            {typeInfo.name}
          </span>
          <div>
            <p className="font-medium text-gray-900 dark:text-white">
              {strategy.amountIn} {strategy.tokenIn} → {strategy.tokenOut}
            </p>
            <p className="text-sm text-gray-500 dark:text-gray-400">
              Created: {strategy.createdAt}
            </p>
          </div>
        </div>

        <span
          className={`px-2 py-1 text-xs font-medium rounded-full ${
            strategy.status === 'active'
              ? 'bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200'
              : 'bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300'
          }`}
        >
          {strategy.status}
        </span>
      </div>

      <div className="mt-4 grid grid-cols-2 md:grid-cols-4 gap-4">
        {strategy.targetPrice && (
          <div>
            <p className="text-sm text-gray-500 dark:text-gray-400">
              Target Price
            </p>
            <p className="font-medium text-gray-900 dark:text-white">
              ${strategy.targetPrice}
            </p>
          </div>
        )}
        {strategy.interval && (
          <div>
            <p className="text-sm text-gray-500 dark:text-gray-400">
              Interval
            </p>
            <p className="font-medium text-gray-900 dark:text-white">
              {strategy.interval}
            </p>
          </div>
        )}
        <div>
          <p className="text-sm text-gray-500 dark:text-gray-400">
            Executions
          </p>
          <p className="font-medium text-gray-900 dark:text-white">
            {strategy.executionCount} / {strategy.maxExecutions}
          </p>
        </div>
        <div>
          <p className="text-sm text-gray-500 dark:text-gray-400">
            Progress
          </p>
          <div className="flex items-center space-x-2">
            <div className="flex-1 h-2 bg-gray-200 dark:bg-gray-600 rounded-full overflow-hidden">
              <div
                className="h-full bg-primary-600 rounded-full"
                style={{
                  width: `${(strategy.executionCount / strategy.maxExecutions) * 100}%`,
                }}
              />
            </div>
            <span className="text-sm text-gray-600 dark:text-gray-400">
              {Math.round((strategy.executionCount / strategy.maxExecutions) * 100)}%
            </span>
          </div>
        </div>
      </div>

      {strategy.status === 'active' && (
        <div className="mt-4 pt-4 border-t border-gray-200 dark:border-gray-700 flex space-x-2">
          <button className="btn-secondary text-sm">
            View Details
          </button>
          <button className="px-4 py-2 text-sm font-medium text-red-600 hover:text-red-700 dark:text-red-400 dark:hover:text-red-300">
            Cancel Strategy
          </button>
        </div>
      )}
    </div>
  );
}
