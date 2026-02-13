'use client';

import { useState } from 'react';
import { useAgentSwap, parseUnits } from '@/hooks/useAgentSwap';
import { TOKENS } from '@/config/tokens';

interface CreateStrategyModalProps {
  onClose: () => void;
}

const strategyTypes = [
  { value: 'LIMIT_ORDER', label: 'Limit Order', description: 'Execute when price reaches target' },
  { value: 'DCA', label: 'DCA (Dollar Cost Average)', description: 'Buy regularly over time' },
  { value: 'TAKE_PROFIT', label: 'Take Profit', description: 'Sell when price rises to target' },
  { value: 'STOP_LOSS', label: 'Stop Loss', description: 'Sell when price falls to target' },
];

export function CreateStrategyModal({ onClose }: CreateStrategyModalProps) {
  const sdk = useAgentSwap();

  const [strategyType, setStrategyType] = useState('LIMIT_ORDER');
  const [tokenIn, setTokenIn] = useState(TOKENS[0].address);
  const [tokenOut, setTokenOut] = useState(TOKENS[1].address);
  const [amountIn, setAmountIn] = useState('');
  const [targetPrice, setTargetPrice] = useState('');
  const [interval, setInterval] = useState('86400'); // 24 hours
  const [maxExecutions, setMaxExecutions] = useState('1');
  const [slippage, setSlippage] = useState('50'); // 0.5%
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState('');

  // Agent 配置
  const [agentTokenId, setAgentTokenId] = useState('1');
  const [agentAccountAddress, setAgentAccountAddress] = useState('');

  const isDCA = strategyType === 'DCA';

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();

    if (!sdk) {
      setError('Please connect wallet first');
      return;
    }
    if (!agentAccountAddress) {
      setError('Please enter your AgentAccount address');
      return;
    }

    setIsLoading(true);
    setError('');

    try {
      const tokenInInfo = TOKENS.find((t) => t.address === tokenIn);
      const decimals = tokenInInfo?.decimals ?? 18;

      const { strategyId, txHash } = await sdk.createStrategy({
        type: strategyType as 'LIMIT_ORDER' | 'DCA' | 'TAKE_PROFIT' | 'STOP_LOSS',
        agentAccount: agentAccountAddress as `0x${string}`,
        agentTokenId: BigInt(agentTokenId),
        tokenIn: tokenIn as `0x${string}`,
        tokenOut: tokenOut as `0x${string}`,
        amountIn: parseUnits(amountIn, decimals),
        targetPrice: targetPrice ? parseUnits(targetPrice, 8) : undefined, // 8 decimals for price
        interval: isDCA ? parseInt(interval) : undefined,
        maxExecutions: parseInt(maxExecutions),
        slippageBps: parseInt(slippage),
      });

      alert(`Strategy created successfully!\n\nStrategy ID: ${strategyId.toString()}\nTx: ${txHash}`);
      onClose();
    } catch (err: any) {
      console.error('Failed to create strategy:', err);
      setError(err.message || 'Failed to create strategy');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center">
      {/* Backdrop */}
      <div className="absolute inset-0 bg-black/50" onClick={onClose} />

      {/* Modal */}
      <div className="relative bg-white dark:bg-gray-800 rounded-xl shadow-xl max-w-lg w-full mx-4 p-6 max-h-[90vh] overflow-y-auto">
        <h2 className="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Create Strategy
        </h2>

        <form onSubmit={handleSubmit} className="space-y-4">
          {/* Agent Account 配置 */}
          <div className="p-3 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg">
            <p className="text-xs text-yellow-800 dark:text-yellow-200 mb-2">
              Agent Configuration
            </p>
            <div className="grid grid-cols-2 gap-2">
              <input
                type="text"
                value={agentTokenId}
                onChange={(e) => setAgentTokenId(e.target.value)}
                placeholder="Agent Token ID"
                className="input text-sm"
              />
              <input
                type="text"
                value={agentAccountAddress}
                onChange={(e) => setAgentAccountAddress(e.target.value)}
                placeholder="AgentAccount Address"
                className="input text-sm"
              />
            </div>
          </div>

          {/* Strategy Type */}
          <div>
            <label className="label">Strategy Type</label>
            <div className="grid grid-cols-2 gap-2">
              {strategyTypes.map((type) => (
                <button
                  key={type.value}
                  type="button"
                  onClick={() => setStrategyType(type.value)}
                  className={`p-3 rounded-lg border text-left transition-colors ${
                    strategyType === type.value
                      ? 'border-primary-600 bg-primary-50 dark:bg-primary-900/20'
                      : 'border-gray-200 dark:border-gray-600 hover:border-gray-300 dark:hover:border-gray-500'
                  }`}
                >
                  <p className="font-medium text-gray-900 dark:text-white text-sm">
                    {type.label}
                  </p>
                  <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">
                    {type.description}
                  </p>
                </button>
              ))}
            </div>
          </div>

          {/* Token Selection */}
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="label">Token In</label>
              <select
                value={tokenIn}
                onChange={(e) => setTokenIn(e.target.value as `0x${string}`)}
                className="input"
              >
                {TOKENS.map((token) => (
                  <option key={token.symbol} value={token.address}>
                    {token.icon} {token.symbol}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="label">Token Out</label>
              <select
                value={tokenOut}
                onChange={(e) => setTokenOut(e.target.value as `0x${string}`)}
                className="input"
              >
                {TOKENS.map((token) => (
                  <option key={token.symbol} value={token.address}>
                    {token.icon} {token.symbol}
                  </option>
                ))}
              </select>
            </div>
          </div>

          {/* Amount */}
          <div>
            <label className="label">
              Amount {isDCA ? 'Per Execution' : 'In'}
            </label>
            <input
              type="number"
              value={amountIn}
              onChange={(e) => setAmountIn(e.target.value)}
              placeholder="100"
              className="input"
              required
            />
          </div>

          {/* Target Price (for non-DCA) */}
          {!isDCA && (
            <div>
              <label className="label">Target Price (USD)</label>
              <input
                type="number"
                value={targetPrice}
                onChange={(e) => setTargetPrice(e.target.value)}
                placeholder="2500"
                className="input"
                required
              />
            </div>
          )}

          {/* Interval (for DCA) */}
          {isDCA && (
            <div>
              <label className="label">Interval</label>
              <select
                value={interval}
                onChange={(e) => setInterval(e.target.value)}
                className="input"
              >
                <option value="3600">Every Hour</option>
                <option value="86400">Every Day</option>
                <option value="604800">Every Week</option>
              </select>
            </div>
          )}

          {/* Max Executions */}
          <div>
            <label className="label">Max Executions</label>
            <input
              type="number"
              value={maxExecutions}
              onChange={(e) => setMaxExecutions(e.target.value)}
              placeholder={isDCA ? '30' : '1'}
              className="input"
              min="1"
              required
            />
          </div>

          {/* Slippage */}
          <div>
            <label className="label">Slippage Tolerance (bps)</label>
            <input
              type="number"
              value={slippage}
              onChange={(e) => setSlippage(e.target.value)}
              placeholder="50"
              className="input"
              min="1"
              max="1000"
            />
            <p className="mt-1 text-xs text-gray-500 dark:text-gray-400">
              {Number(slippage) / 100}% slippage
            </p>
          </div>

          {/* Error Message */}
          {error && (
            <div className="p-3 bg-red-100 dark:bg-red-900/20 text-red-700 dark:text-red-300 rounded-lg text-sm">
              {error}
            </div>
          )}

          {/* Buttons */}
          <div className="flex space-x-3 pt-4">
            <button
              type="button"
              onClick={onClose}
              className="flex-1 btn-secondary"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={isLoading || !sdk || !agentAccountAddress}
              className="flex-1 btn-primary disabled:opacity-50"
            >
              {isLoading ? 'Creating...' : 'Create Strategy'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
