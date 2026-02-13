'use client';

import Link from 'next/link';
import { useAccount } from 'wagmi';
import { StatsCard } from '@/components/StatsCard';
import { RecentSwaps } from '@/components/RecentSwaps';
import { AgentList } from '@/components/AgentList';

export default function Dashboard() {
  const { isConnected } = useAccount();

  return (
    <div className="space-y-8">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-3xl font-bold text-gray-900 dark:text-white">
            Dashboard
          </h1>
          <p className="mt-2 text-gray-600 dark:text-gray-400">
            Overview of your AI Agent trading activities
          </p>
        </div>
        {isConnected && (
          <Link
            href="/agents"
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
            Register Agent
          </Link>
        )}
      </div>

      {/* Stats Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <StatsCard
          title="Total Agents"
          value="0"
          change="--"
          changeType="neutral"
        />
        <StatsCard
          title="Active Strategies"
          value="0"
          change="--"
          changeType="neutral"
        />
        <StatsCard
          title="Total Volume"
          value="$0"
          change="--"
          changeType="neutral"
        />
        <StatsCard
          title="Avg Reputation"
          value="--"
          change="--"
          changeType="neutral"
        />
      </div>

      {/* Content Grid */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-8">
        {/* Recent Swaps */}
        <div className="card">
          <h2 className="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Recent Swaps
          </h2>
          <RecentSwaps />
        </div>

        {/* Your Agents */}
        <div className="card">
          <h2 className="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Your Agents
          </h2>
          {isConnected ? (
            <AgentList />
          ) : (
            <p className="text-gray-500 dark:text-gray-400">
              Connect wallet to view your agents
            </p>
          )}
        </div>
      </div>
    </div>
  );
}
