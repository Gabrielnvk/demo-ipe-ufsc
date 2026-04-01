"use client";

import { useReadContract } from "wagmi";
import { formatEther } from "viem";
import { PAYMENT_SPLITTER_ADDRESS, PAYMENT_SPLITTER_ABI } from "@/lib/contracts";

export function ContractBalance() {
  const { data: balance, isLoading } = useReadContract({
    address: PAYMENT_SPLITTER_ADDRESS,
    abi: PAYMENT_SPLITTER_ABI,
    functionName: "getBalance",
    query: { refetchInterval: 4000 },
  });

  return (
    <div className="rounded-xl border border-gray-800 bg-gray-900 p-6">
      <h2 className="text-sm font-medium text-gray-400 uppercase tracking-wider">
        Contract Balance
      </h2>
      <p className="mt-2 text-4xl font-bold text-white">
        {isLoading ? (
          <span className="text-gray-600">Loading...</span>
        ) : (
          <>
            {formatEther(balance ?? 0n)}{" "}
            <span className="text-lg text-gray-400">ETH</span>
          </>
        )}
      </p>
    </div>
  );
}
