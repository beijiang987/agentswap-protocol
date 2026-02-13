'use client';

import { useState } from 'react';
import { useAgentSwap } from '@/hooks/useAgentSwap';

interface RegisterAgentModalProps {
  onClose: () => void;
}

export function RegisterAgentModal({ onClose }: RegisterAgentModalProps) {
  const sdk = useAgentSwap();

  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState('');

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();

    if (!sdk) {
      setError('Please connect wallet first');
      return;
    }

    setIsLoading(true);
    setError('');

    try {
      // 构建 metadata URI（简化版使用 data URI）
      const metadata = {
        name,
        description,
        type: 'trading-agent',
        version: '1.0.0',
      };
      const metadataURI = `data:application/json,${encodeURIComponent(JSON.stringify(metadata))}`;

      const { tokenId, txHash } = await sdk.registerAgent(metadataURI);

      alert(`Agent registered successfully!\n\nToken ID: ${tokenId.toString()}\nTx: ${txHash}`);
      onClose();
    } catch (err: any) {
      console.error('Failed to register agent:', err);
      setError(err.message || 'Failed to register agent');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center">
      {/* Backdrop */}
      <div
        className="absolute inset-0 bg-black/50"
        onClick={onClose}
      />

      {/* Modal */}
      <div className="relative bg-white dark:bg-gray-800 rounded-xl shadow-xl max-w-md w-full mx-4 p-6">
        <h2 className="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Register New Agent
        </h2>

        <form onSubmit={handleSubmit} className="space-y-4">
          <div>
            <label className="label">Agent Name</label>
            <input
              type="text"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="My Trading Bot"
              className="input"
              required
            />
          </div>

          <div>
            <label className="label">Description</label>
            <textarea
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder="Describe what your agent does..."
              className="input min-h-[100px]"
              required
            />
          </div>

          {/* Error Message */}
          {error && (
            <div className="p-3 bg-red-100 dark:bg-red-900/20 text-red-700 dark:text-red-300 rounded-lg text-sm">
              {error}
            </div>
          )}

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
              disabled={isLoading || !sdk}
              className="flex-1 btn-primary disabled:opacity-50"
            >
              {isLoading ? 'Registering...' : 'Register Agent'}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
