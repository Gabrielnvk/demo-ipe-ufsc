"use client";

import { useReadContract, useReadContracts } from "wagmi";
import { PAYMENT_SPLITTER_ADDRESS, PAYMENT_SPLITTER_ABI } from "@/lib/contracts";

export function RecipientList() {
  const { data: payees, isLoading: payeesLoading } = useReadContract({
    address: PAYMENT_SPLITTER_ADDRESS,
    abi: PAYMENT_SPLITTER_ABI,
    functionName: "getPayees",
    query: { refetchInterval: 4000 },
  });

  const { data: sharesData } = useReadContracts({
    contracts: (payees ?? []).map((payee) => ({
      address: PAYMENT_SPLITTER_ADDRESS,
      abi: PAYMENT_SPLITTER_ABI,
      functionName: "getShares" as const,
      args: [payee] as const,
    })),
    query: { enabled: !!payees && payees.length > 0 },
  });

  if (payeesLoading) {
    return (
      <div className="rounded-xl border border-gray-800 bg-gray-900 p-6">
        <h2 className="text-sm font-medium text-gray-400 uppercase tracking-wider">
          Recipients
        </h2>
        <p className="mt-4 text-gray-600">Loading...</p>
      </div>
    );
  }

  if (!payees || payees.length === 0) {
    return (
      <div className="rounded-xl border border-gray-800 bg-gray-900 p-6">
        <h2 className="text-sm font-medium text-gray-400 uppercase tracking-wider">
          Recipients
        </h2>
        <p className="mt-4 text-gray-500">No recipients configured yet.</p>
      </div>
    );
  }

  return (
    <div className="rounded-xl border border-gray-800 bg-gray-900 p-6">
      <h2 className="text-sm font-medium text-gray-400 uppercase tracking-wider">
        Recipients
      </h2>
      <div className="mt-4 space-y-3">
        {payees.map((payee, i) => {
          const share = sharesData?.[i]?.result as bigint | undefined;
          const percentage = share ? Number(share) / 100 : 0;

          return (
            <div
              key={payee}
              className="flex items-center justify-between rounded-lg bg-gray-800/50 px-4 py-3"
            >
              <div className="flex items-center gap-3">
                <div className="h-8 w-8 rounded-full bg-blue-500/20 flex items-center justify-center text-xs font-bold text-blue-400">
                  {i + 1}
                </div>
                <span className="font-mono text-sm text-gray-300">
                  {payee.slice(0, 6)}...{payee.slice(-4)}
                </span>
              </div>
              <div className="text-right">
                <span className="text-lg font-semibold text-white">
                  {percentage}%
                </span>
                <span className="ml-1 text-xs text-gray-500">
                  ({share?.toString() ?? "0"} bps)
                </span>
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}
