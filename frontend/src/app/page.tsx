"use client";

import { ConnectButton } from "@rainbow-me/rainbowkit";
import { ContractBalance } from "@/components/ContractBalance";
import { RecipientList } from "@/components/RecipientList";
import { WalletInfo } from "@/components/WalletInfo";
import { OwnerPanel } from "@/components/OwnerPanel";
import { useAccount } from "wagmi";

export default function Home() {
  const { isConnected } = useAccount();

  return (
    <main className="mx-auto w-full max-w-2xl px-4 py-12">
      <header className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold">Payment Splitter</h1>
          <p className="text-sm text-gray-400">IPE UFSC Demo — Base Mainnet</p>
        </div>
        <ConnectButton />
      </header>

      <div className="mt-10 space-y-6">
        <ContractBalance />
        {isConnected && <WalletInfo />}
        <RecipientList />
        {isConnected && <OwnerPanel />}
      </div>

      <footer className="mt-16 text-center text-xs text-gray-600">
        Built with Foundry + Next.js + wagmi + RainbowKit on Base
      </footer>
    </main>
  );
}
