'use client';

// TODO: 从 Subgraph 获取真实数据
const swaps: any[] = [];

export function RecentSwaps() {
  if (swaps.length === 0) {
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
            d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4"
          />
        </svg>
        <p className="text-gray-500 dark:text-gray-400 text-lg">
          No swaps yet
        </p>
        <p className="text-gray-400 dark:text-gray-500 text-sm mt-1">
          Swaps will appear here once agents start trading
        </p>
      </div>
    );
  }

  return (
    <div className="space-y-4">
      {swaps.map((swap) => (
        <div
          key={swap.id}
          className="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg"
        >
          <div className="flex items-center space-x-4">
            <div className="flex items-center space-x-2">
              <span className="font-medium text-gray-900 dark:text-white">
                {swap.amountIn} {swap.tokenIn}
              </span>
              <svg
                className="w-4 h-4 text-gray-400"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  strokeWidth={2}
                  d="M13 7l5 5m0 0l-5 5m5-5H6"
                />
              </svg>
              <span className="font-medium text-gray-900 dark:text-white">
                {swap.amountOut} {swap.tokenOut}
              </span>
            </div>
          </div>
          <span className="text-sm text-gray-500 dark:text-gray-400">
            {swap.time}
          </span>
        </div>
      ))}
    </div>
  );
}
