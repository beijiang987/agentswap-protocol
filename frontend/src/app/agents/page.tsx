'use client';

import { useState } from 'react';
import { useAccount } from 'wagmi';
import { RegisterAgentModal } from '@/components/RegisterAgentModal';

// TODO: 从合约/Subgraph 获取真实数据
const agents: any[] = [];

export default function AgentsPage() {
  const { isConnected } = useAccount();
  const [showRegisterModal, setShowRegisterModal] = useState(false);

  return (
    <div className="space-y-8">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-3xl font-bold text-gray-900 dark:text-white">
            AI Agents
          </h1>
          <p className="mt-2 text-gray-600 dark:text-gray-400">
            Manage your registered AI Agents
          </p>
        </div>
        {isConnected && (
          <button
            onClick={() => setShowRegisterModal(true)}
            className="btn-primary"
          >
            Register New Agent
          </button>
        )}
      </div>

      {/* Agent Grid */}
      {isConnected ? (
        agents.length > 0 ? (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            {agents.map((agent) => (
              <AgentCard
                key={agent.id}
                id={agent.id}
                name={agent.name}
                metadataURI={agent.metadataURI}
                reputation={agent.reputation}
                totalTrades={agent.totalTrades}
                isActive={agent.isActive}
              />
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
                d="M9.75 17L9 20l-1 1h8l-1-1-.75-3M3 13h18M5 17h14a2 2 0 002-2V5a2 2 0 00-2-2H5a2 2 0 00-2 2v10a2 2 0 002 2z"
              />
            </svg>
            <p className="text-xl text-gray-600 dark:text-gray-300 mb-2">
              No agents registered yet
            </p>
            <p className="text-gray-500 dark:text-gray-400 mb-8">
              Register your first AI Agent to get started
            </p>
            <button
              onClick={() => setShowRegisterModal(true)}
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
            </button>
          </div>
        )
      ) : (
        <div className="card text-center py-12">
          <p className="text-gray-500 dark:text-gray-400">
            Connect your wallet to view and manage your AI Agents
          </p>
        </div>
      )}

      {/* Register Modal */}
      {showRegisterModal && (
        <RegisterAgentModal onClose={() => setShowRegisterModal(false)} />
      )}
    </div>
  );
}

interface AgentCardProps {
  id: string;
  name: string;
  metadataURI: string;
  reputation: number;
  totalTrades: number;
  isActive: boolean;
}

function AgentCard({
  id,
  name,
  metadataURI,
  reputation,
  totalTrades,
  isActive,
}: AgentCardProps) {
  return (
    <div className="card hover:shadow-xl transition-shadow">
      <div className="flex items-start justify-between">
        <div>
          <h3 className="text-lg font-semibold text-gray-900 dark:text-white">
            {name}
          </h3>
          <p className="text-sm text-gray-500 dark:text-gray-400">
            Token ID: #{id}
          </p>
        </div>
        <span
          className={`px-2 py-1 text-xs font-medium rounded-full ${
            isActive
              ? 'bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200'
              : 'bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300'
          }`}
        >
          {isActive ? 'Active' : 'Inactive'}
        </span>
      </div>

      <div className="mt-4 space-y-3">
        <div className="flex items-center justify-between">
          <span className="text-sm text-gray-500 dark:text-gray-400">
            Reputation
          </span>
          <div className="flex items-center space-x-2">
            <div className="w-24 h-2 bg-gray-200 dark:bg-gray-600 rounded-full overflow-hidden">
              <div
                className={`h-full rounded-full ${
                  reputation >= 80
                    ? 'bg-green-500'
                    : reputation >= 60
                    ? 'bg-yellow-500'
                    : 'bg-red-500'
                }`}
                style={{ width: `${reputation}%` }}
              />
            </div>
            <span className="text-sm font-medium text-gray-900 dark:text-white">
              {reputation}
            </span>
          </div>
        </div>

        <div className="flex items-center justify-between">
          <span className="text-sm text-gray-500 dark:text-gray-400">
            Total Trades
          </span>
          <span className="text-sm font-medium text-gray-900 dark:text-white">
            {totalTrades}
          </span>
        </div>
      </div>

      <div className="mt-4 pt-4 border-t border-gray-200 dark:border-gray-700 flex space-x-2">
        <button className="flex-1 btn-secondary text-sm">
          View Details
        </button>
        <button className="flex-1 btn-primary text-sm">
          Create Strategy
        </button>
      </div>
    </div>
  );
}
