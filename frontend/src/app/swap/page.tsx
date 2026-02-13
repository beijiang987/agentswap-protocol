'use client';

import { useState } from 'react';
import { useAccount } from 'wagmi';
import { useAgentSwap, parseUnits, formatUnits } from '@/hooks/useAgentSwap';
import { TOKENS, Token } from '@/config/tokens';

export default function SwapPage() {
  const { isConnected } = useAccount();
  const sdk = useAgentSwap();

  const [tokenIn, setTokenIn] = useState<Token>(TOKENS[0]);
  const [tokenOut, setTokenOut] = useState<Token>(TOKENS[1]);
  const [amountIn, setAmountIn] = useState('');
  const [amountOut, setAmountOut] = useState('');
  const [slippage, setSlippage] = useState('0.5');
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState('');

  // Agent 配置（实际应该从用户选择或链上查询）
  const [agentTokenId, setAgentTokenId] = useState('1');
  const [agentAccountAddress, setAgentAccountAddress] = useState('');

  const handleSwap = async () => {
    if (!sdk) {
      setError('Please connect wallet');
      return;
    }
    if (!agentAccountAddress) {
      setError('Please enter your AgentAccount address');
      return;
    }

    setIsLoading(true);
    setError('');

    try {
      const { amountOut: resultAmount, txHash } = await sdk.swap({
        agentAccount: agentAccountAddress as `0x${string}`,
        agentTokenId: BigInt(agentTokenId),
        tokenIn: tokenIn.address,
        tokenOut: tokenOut.address,
        amountIn: parseUnits(amountIn, tokenIn.decimals),
        slippageBps: Math.round(parseFloat(slippage) * 100),
      });

      setAmountOut(formatUnits(resultAmount, tokenOut.decimals));
      alert(`Swap success! Got ${formatUnits(resultAmount, tokenOut.decimals)} ${tokenOut.symbol}\nTx: ${txHash}`);
    } catch (err: any) {
      console.error('Swap failed:', err);
      setError(err.message || 'Swap failed');
    } finally {
      setIsLoading(false);
    }
  };

  const switchTokens = () => {
    setTokenIn(tokenOut);
    setTokenOut(tokenIn);
    setAmountIn(amountOut);
    setAmountOut(amountIn);
  };

  return (
    <div className="max-w-lg mx-auto">
      <h1 className="text-3xl font-bold text-gray-900 dark:text-white mb-8 text-center">
        Swap
      </h1>

      <div className="card">
        {/* Agent Account 配置 */}
        <div className="mb-6 p-4 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg">
          <p className="text-sm text-yellow-800 dark:text-yellow-200 mb-2">
            Agent Configuration (for testing)
          </p>
          <div className="space-y-2">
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
              placeholder="AgentAccount Address (0x...)"
              className="input text-sm"
            />
          </div>
        </div>

        {/* Token In */}
        <div className="space-y-2">
          <label className="label">You Pay</label>
          <div className="flex space-x-3">
            <input
              type="number"
              value={amountIn}
              onChange={(e) => setAmountIn(e.target.value)}
              placeholder="0.0"
              className="input flex-1 text-2xl"
            />
            <select
              value={tokenIn.symbol}
              onChange={(e) => {
                const token = TOKENS.find((t) => t.symbol === e.target.value);
                if (token) setTokenIn(token);
              }}
              className="input w-32"
            >
              {TOKENS.map((token) => (
                <option key={token.symbol} value={token.symbol}>
                  {token.icon} {token.symbol}
                </option>
              ))}
            </select>
          </div>
        </div>

        {/* Switch Button */}
        <div className="flex justify-center my-4">
          <button
            onClick={switchTokens}
            className="p-2 bg-gray-100 dark:bg-gray-700 rounded-full hover:bg-gray-200 dark:hover:bg-gray-600 transition-colors"
          >
            <svg
              className="w-6 h-6 text-gray-600 dark:text-gray-300"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                strokeLinecap="round"
                strokeLinejoin="round"
                strokeWidth={2}
                d="M7 16V4m0 0L3 8m4-4l4 4m6 0v12m0 0l4-4m-4 4l-4-4"
              />
            </svg>
          </button>
        </div>

        {/* Token Out */}
        <div className="space-y-2">
          <label className="label">You Receive</label>
          <div className="flex space-x-3">
            <input
              type="number"
              value={amountOut}
              onChange={(e) => setAmountOut(e.target.value)}
              placeholder="0.0"
              className="input flex-1 text-2xl"
              disabled
            />
            <select
              value={tokenOut.symbol}
              onChange={(e) => {
                const token = TOKENS.find((t) => t.symbol === e.target.value);
                if (token) setTokenOut(token);
              }}
              className="input w-32"
            >
              {TOKENS.map((token) => (
                <option key={token.symbol} value={token.symbol}>
                  {token.icon} {token.symbol}
                </option>
              ))}
            </select>
          </div>
        </div>

        {/* Slippage */}
        <div className="mt-6 p-4 bg-gray-50 dark:bg-gray-700 rounded-lg">
          <div className="flex items-center justify-between">
            <span className="text-sm text-gray-600 dark:text-gray-300">
              Slippage Tolerance
            </span>
            <div className="flex items-center space-x-2">
              {['0.1', '0.5', '1.0'].map((value) => (
                <button
                  key={value}
                  onClick={() => setSlippage(value)}
                  className={`px-3 py-1 text-sm rounded-lg ${
                    slippage === value
                      ? 'bg-primary-600 text-white'
                      : 'bg-gray-200 dark:bg-gray-600 text-gray-700 dark:text-gray-300'
                  }`}
                >
                  {value}%
                </button>
              ))}
              <input
                type="number"
                value={slippage}
                onChange={(e) => setSlippage(e.target.value)}
                className="input w-20 text-sm text-center"
                step="0.1"
                min="0.01"
                max="50"
              />
            </div>
          </div>
        </div>

        {/* Error Message */}
        {error && (
          <div className="mt-4 p-3 bg-red-100 dark:bg-red-900/20 text-red-700 dark:text-red-300 rounded-lg text-sm">
            {error}
          </div>
        )}

        {/* Swap Button */}
        <button
          onClick={handleSwap}
          disabled={!isConnected || !amountIn || isLoading || !agentAccountAddress}
          className="w-full btn-primary mt-6 py-3 text-lg disabled:opacity-50"
        >
          {!isConnected
            ? 'Connect Wallet'
            : !agentAccountAddress
            ? 'Enter AgentAccount'
            : isLoading
            ? 'Swapping...'
            : 'Swap'}
        </button>
      </div>
    </div>
  );
}
