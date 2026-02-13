'use client';

import Link from 'next/link';

// TODO: 从合约/Subgraph 获取真实数据
const agents: any[] = [];

export function AgentList() {
  if (agents.length === 0) {
    return (
      <div className="flex flex-col items-center justify-center py-12 text-center">
        <svg
          className="w-16 h-16 text-gray-300 dark:text-gray-600 mb-4"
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
        <p className="text-gray-500 dark:text-gray-400 text-lg mb-2">
          No agents registered
        </p>
        <p className="text-gray-400 dark:text-gray-500 text-sm mb-6">
          Register your first agent to get started
        </p>
        <Link
          href="/agents"
          className="inline-flex items-center px-5 py-2.5 bg-blue-600 hover:bg-blue-700 text-white font-medium rounded-lg transition-colors"
        >
          <svg
            className="w-4 h-4 mr-2"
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
      </div>
    );
  }

  return (
    <div className="space-y-4">
      {agents.map((agent) => (
        <Link
          key={agent.id}
          href={`/agents/${agent.id}`}
          className="block p-4 bg-gray-50 dark:bg-gray-700 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-600 transition-colors"
        >
          <div className="flex items-center justify-between">
            <div>
              <h3 className="font-medium text-gray-900 dark:text-white">
                {agent.name}
              </h3>
              <p className="text-sm text-gray-500 dark:text-gray-400">
                {agent.strategies} active strategies
              </p>
            </div>
            <div className="text-right">
              <div className="flex items-center space-x-2">
                <span className="text-sm text-gray-500 dark:text-gray-400">
                  Reputation:
                </span>
                <span
                  className={`font-medium ${
                    agent.reputation >= 80
                      ? 'text-green-600 dark:text-green-400'
                      : agent.reputation >= 60
                      ? 'text-yellow-600 dark:text-yellow-400'
                      : 'text-red-600 dark:text-red-400'
                  }`}
                >
                  {agent.reputation}
                </span>
              </div>
              <p className="text-sm text-gray-500 dark:text-gray-400">
                Volume: {agent.volume}
              </p>
            </div>
          </div>
        </Link>
      ))}
    </div>
  );
}
