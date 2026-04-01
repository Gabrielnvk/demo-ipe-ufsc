"use client";

import { useState } from "react";
import { useSendTransaction } from "wagmi";
import { parseEther } from "viem";
import { PAYMENT_SPLITTER_ADDRESS } from "@/lib/contracts";
import { TxStatus } from "./TxStatus";

export function DepositForm() {
  const [amount, setAmount] = useState("");
  const { sendTransaction, data: hash, isPending, error } = useSendTransaction();

  function handleDeposit(e: React.FormEvent) {
    e.preventDefault();
    if (!amount || parseFloat(amount) <= 0) return;

    sendTransaction({
      to: PAYMENT_SPLITTER_ADDRESS,
      value: parseEther(amount),
    });
  }

  return (
    <form onSubmit={handleDeposit} className="space-y-3">
      <h3 className="text-sm font-medium text-gray-400 uppercase tracking-wider">
        Deposit ETH
      </h3>
      <div className="flex gap-3">
        <input
          type="number"
          step="0.001"
          min="0"
          placeholder="0.01"
          value={amount}
          onChange={(e) => setAmount(e.target.value)}
          className="flex-1 rounded-lg border border-gray-700 bg-gray-800 px-4 py-3 text-white placeholder-gray-500 focus:border-blue-500 focus:outline-none"
        />
        <button
          type="submit"
          disabled={isPending || !amount}
          className="rounded-lg bg-blue-600 px-6 py-3 font-medium text-white transition-colors hover:bg-blue-500 disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {isPending ? "Sending..." : "Deposit"}
        </button>
      </div>
      {error && (
        <p className="text-sm text-red-400">
          {error.message.slice(0, 100)}
        </p>
      )}
      <TxStatus hash={hash} />
    </form>
  );
}
