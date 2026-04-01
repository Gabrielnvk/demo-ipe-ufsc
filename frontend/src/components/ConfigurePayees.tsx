"use client";

import { useState } from "react";
import { useWriteContract } from "wagmi";
import { isAddress } from "viem";
import { PAYMENT_SPLITTER_ADDRESS, PAYMENT_SPLITTER_ABI } from "@/lib/contracts";
import { TxStatus } from "./TxStatus";

interface Recipient {
  address: string;
  share: string;
}

export function ConfigurePayees() {
  const [recipients, setRecipients] = useState<Recipient[]>([
    { address: "", share: "" },
  ]);
  const { writeContract, data: hash, isPending, error } = useWriteContract();

  const totalShares = recipients.reduce(
    (sum, r) => sum + (parseFloat(r.share) || 0),
    0
  );
  const isValid =
    recipients.length > 0 &&
    recipients.every((r) => isAddress(r.address) && parseFloat(r.share) > 0) &&
    totalShares === 100;

  function addRecipient() {
    if (recipients.length >= 10) return;
    setRecipients([...recipients, { address: "", share: "" }]);
  }

  function removeRecipient(index: number) {
    setRecipients(recipients.filter((_, i) => i !== index));
  }

  function updateRecipient(index: number, field: keyof Recipient, value: string) {
    const updated = [...recipients];
    updated[index] = { ...updated[index], [field]: value };
    setRecipients(updated);
  }

  function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!isValid) return;

    const addresses = recipients.map((r) => r.address as `0x${string}`);
    const shares = recipients.map((r) =>
      BigInt(Math.round(parseFloat(r.share) * 100))
    );

    writeContract({
      address: PAYMENT_SPLITTER_ADDRESS,
      abi: PAYMENT_SPLITTER_ABI,
      functionName: "setPayees",
      args: [addresses, shares],
    });
  }

  return (
    <form onSubmit={handleSubmit} className="space-y-4">
      <div className="flex items-center justify-between">
        <h3 className="text-sm font-medium text-gray-400 uppercase tracking-wider">
          Configure Recipients
        </h3>
        <span
          className={`text-sm font-medium ${
            totalShares === 100
              ? "text-green-400"
              : totalShares > 100
                ? "text-red-400"
                : "text-yellow-400"
          }`}
        >
          Total: {totalShares}%{" "}
          {totalShares === 100 ? "" : totalShares > 100 ? "(exceeds 100%)" : "(must equal 100%)"}
        </span>
      </div>

      <div className="space-y-3">
        {recipients.map((recipient, i) => (
          <div key={i} className="flex gap-2">
            <input
              type="text"
              placeholder="0x..."
              value={recipient.address}
              onChange={(e) => updateRecipient(i, "address", e.target.value)}
              className={`flex-1 rounded-lg border bg-gray-800 px-4 py-3 font-mono text-sm text-white placeholder-gray-500 focus:outline-none ${
                recipient.address && !isAddress(recipient.address)
                  ? "border-red-500"
                  : "border-gray-700 focus:border-blue-500"
              }`}
            />
            <input
              type="number"
              step="0.01"
              min="0"
              max="100"
              placeholder="%"
              value={recipient.share}
              onChange={(e) => updateRecipient(i, "share", e.target.value)}
              className="w-24 rounded-lg border border-gray-700 bg-gray-800 px-4 py-3 text-white placeholder-gray-500 focus:border-blue-500 focus:outline-none"
            />
            {recipients.length > 1 && (
              <button
                type="button"
                onClick={() => removeRecipient(i)}
                className="rounded-lg border border-gray-700 px-3 py-3 text-gray-400 transition-colors hover:border-red-500 hover:text-red-400"
              >
                X
              </button>
            )}
          </div>
        ))}
      </div>

      <div className="flex gap-3">
        <button
          type="button"
          onClick={addRecipient}
          disabled={recipients.length >= 10}
          className="rounded-lg border border-gray-700 px-4 py-2 text-sm text-gray-300 transition-colors hover:border-gray-500 disabled:opacity-50"
        >
          + Add Recipient
        </button>
        <button
          type="submit"
          disabled={!isValid || isPending}
          className="rounded-lg bg-blue-600 px-6 py-2 text-sm font-medium text-white transition-colors hover:bg-blue-500 disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {isPending ? "Confirming..." : "Set Payees"}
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
