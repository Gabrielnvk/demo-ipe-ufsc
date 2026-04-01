"use client";

import { useAccount, useBalance } from "wagmi";
import { formatEther } from "viem";

export function WalletInfo() {
  const { address, isConnected } = useAccount();
  const { data: balance } = useBalance({ address });

  if (!isConnected || !address) return null;

  return (
    <div className="rounded-xl border border-gray-800 bg-gray-900 p-6">
      <h2 className="text-sm font-medium text-gray-400 uppercase tracking-wider">
        Your Wallet
      </h2>
      <div className="mt-3 space-y-2">
        <p className="font-mono text-sm text-gray-300">
          {address.slice(0, 6)}...{address.slice(-4)}
        </p>
        <p className="text-2xl font-bold text-white">
          {balance ? formatEther(balance.value) : "0"}{" "}
          <span className="text-sm text-gray-400">ETH</span>
        </p>
      </div>
    </div>
  );
}
