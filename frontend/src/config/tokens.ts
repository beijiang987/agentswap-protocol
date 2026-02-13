// Base Sepolia 真实 Token 地址
export const TOKENS = [
  {
    symbol: 'USDC',
    address: '0x036CbD53842c5426634e7929541eC2318f3dCF7e' as `0x${string}`,
    decimals: 6,
    icon: '$',
  },
  {
    symbol: 'WETH',
    address: '0x4200000000000000000000000000000000000006' as `0x${string}`,
    decimals: 18,
    icon: 'Ξ',
  },
  {
    symbol: 'DAI',
    address: '0x7683022d84F726a96c4A6611cD31DBf5409c0Ac9' as `0x${string}`,
    decimals: 18,
    icon: 'D',
  },
] as const;

export type Token = (typeof TOKENS)[number];

export function getTokenBySymbol(symbol: string): Token | undefined {
  return TOKENS.find((t) => t.symbol === symbol);
}

export function getTokenByAddress(address: string): Token | undefined {
  return TOKENS.find((t) => t.address.toLowerCase() === address.toLowerCase());
}
