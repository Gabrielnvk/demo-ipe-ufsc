"use client";

import { useAccount, useReadContract } from "wagmi";
import { PAYMENT_SPLITTER_ADDRESS, PAYMENT_SPLITTER_ABI } from "@/lib/contracts";
import { DepositForm } from "./DepositForm";
import { ConfigurePayees } from "./ConfigurePayees";
import { DistributeButton } from "./DistributeButton";

export function OwnerPanel() {
  const { address } = useAccount();

  const { data: owner } = useReadContract({
    address: PAYMENT_SPLITTER_ADDRESS,
    abi: PAYMENT_SPLITTER_ABI,
    functionName: "owner",
  });

  const isOwner = address && owner && address.toLowerCase() === owner.toLowerCase();

  if (!isOwner) return null;

  return (
    <div className="rounded-xl border border-blue-500/30 bg-blue-950/20 p-6 space-y-8">
      <div className="flex items-center gap-2">
        <div className="h-2 w-2 rounded-full bg-blue-400" />
        <h2 className="text-sm font-medium text-blue-400 uppercase tracking-wider">
          Owner Panel
        </h2>
      </div>

      <DepositForm />
      <ConfigurePayees />
      <DistributeButton />
    </div>
  );
}
