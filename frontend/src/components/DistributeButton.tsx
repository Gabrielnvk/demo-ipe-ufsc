"use client";

import { useWriteContract, useReadContract } from "wagmi";
import { formatEther } from "viem";
import { PAYMENT_SPLITTER_ADDRESS, PAYMENT_SPLITTER_ABI } from "@/lib/contracts";
import { TxStatus } from "./TxStatus";

export function DistributeButton() {
  const { writeContract, data: hash, isPending, error } = useWriteContract();

  const { data: balance } = useReadContract({
    address: PAYMENT_SPLITTER_ADDRESS,
    abi: PAYMENT_SPLITTER_ABI,
    functionName: "getBalance",
    query: { refetchInterval: 4000 },
  });

  const { data: payees } = useReadContract({
    address: PAYMENT_SPLITTER_ADDRESS,
    abi: PAYMENT_SPLITTER_ABI,
    functionName: "getPayees",
    query: { refetchInterval: 4000 },
  });

  const hasBalance = balance && balance > 0n;
  const hasPayees = payees && payees.length > 0;
  const canDistribute = hasBalance && hasPayees;

  function handleDistribute() {
    writeContract({
      address: PAYMENT_SPLITTER_ADDRESS,
      abi: PAYMENT_SPLITTER_ABI,
      functionName: "distribute",
    });
  }

  return (
    <div className="space-y-3">
      <h3 className="text-sm font-medium text-gray-400 uppercase tracking-wider">
        Distribute
      </h3>
      <button
        onClick={handleDistribute}
        disabled={!canDistribute || isPending}
        className="w-full rounded-lg bg-green-600 px-6 py-4 text-lg font-bold text-white transition-colors hover:bg-green-500 disabled:opacity-50 disabled:cursor-not-allowed"
      >
        {isPending
          ? "Distributing..."
          : canDistribute
            ? `Distribute ${formatEther(balance!)} ETH to ${payees!.length} recipients`
            : !hasPayees
              ? "No recipients configured"
              : "No ETH to distribute"}
      </button>
      {error && (
        <p className="text-sm text-red-400">
          {error.message.slice(0, 100)}
        </p>
      )}
      <TxStatus hash={hash} />
    </div>
  );
}
