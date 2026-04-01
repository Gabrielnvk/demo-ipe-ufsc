"use client";

import { useWaitForTransactionReceipt } from "wagmi";
import type { Hash } from "viem";

export function TxStatus({ hash }: { hash?: Hash }) {
  const { isLoading, isSuccess, isError } = useWaitForTransactionReceipt({
    hash,
  });

  if (!hash) return null;

  return (
    <div
      className={`mt-3 rounded-lg px-4 py-3 text-sm font-medium ${
        isLoading
          ? "bg-yellow-500/10 text-yellow-400 border border-yellow-500/20"
          : isSuccess
            ? "bg-green-500/10 text-green-400 border border-green-500/20"
            : isError
              ? "bg-red-500/10 text-red-400 border border-red-500/20"
              : "bg-gray-800 text-gray-400"
      }`}
    >
      {isLoading && "Transaction pending..."}
      {isSuccess && "Transaction confirmed!"}
      {isError && "Transaction failed."}
      <a
        href={`https://basescan.org/tx/${hash}`}
        target="_blank"
        rel="noopener noreferrer"
        className="ml-2 underline opacity-70 hover:opacity-100"
      >
        View on BaseScan
      </a>
    </div>
  );
}
