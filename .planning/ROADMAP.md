# Roadmap: Demo IPE UFSC — Payment Splitter

**Phases:** 3
**Requirements:** 25 listed (file header states 20; all listed requirements are mapped)
**Coverage:** 100%

---

## Phase 1: Contract Foundation

**Goal:** Write, test, and deploy a correct, secure ETH payment splitter contract on Base Mainnet so the on-chain logic is fully verified before any UI is built.

**Requirements:** CORE-01, CORE-02, CORE-03, CORE-04, CORE-05, CORE-06, SEC-01, SEC-02, SEC-03, SEC-04, SEC-05, TEST-01, TEST-02, TEST-03, TEST-04

### Success Criteria
1. `forge test -vvv` passes 100% — deposit, distribute, rounding, and edge-case tests all green.
2. Contract is deployed and source-verified on Basescan; anyone can read the ABI and storage on-chain.
3. A manual `cast send` + `cast call releasable` round-trip on Base Mainnet returns correct split amounts for 3 test recipients.

### Plans
- Plan 1.1: Write `PaymentSplitter.sol` — constructor with `address[] payees` + `uint256[] shares`, `receive()`, push `distribute()` with `ReentrancyGuard`, cumulative share math (OZ model), `Ownable`, events (`PaymentReceived`, `SharesUpdated`, `PaymentDistributed`), and all SEC guards.
- Plan 1.2: Write `PaymentSplitter.t.sol` Foundry test suite covering all TEST requirements, then write `Deploy.s.sol` and deploy + verify to Base Mainnet with `forge script --broadcast --verify`.

---

## Phase 2: Frontend Shell

**Goal:** Scaffold the Next.js app, connect it to Base Mainnet via RainbowKit, and display live contract state (balance, recipients, shares) in a read-only dashboard — proving the frontend talks to the contract before any write flows are wired.

**Requirements:** WALL-01, WALL-02, WALL-03, DISP-01, DISP-02, DISP-03

### Success Criteria
1. A visitor can open the app, connect MetaMask on Base Mainnet via RainbowKit, and see their wallet address and ETH balance rendered correctly.
2. The dashboard shows all configured recipient addresses with their share percentages pulled live from the contract via `useReadContract`.
3. The contract's current ETH balance updates in the UI within 2 blocks of a `cast send` directly to the contract address (no UI interaction required).

### Plans
- Plan 2.1: Scaffold Next.js 15 + wagmi + RainbowKit + TanStack Query, configure Base Mainnet with fallback transports and WalletConnect Project ID, add `Providers` component with `'use client'` and mounted guard, wire wallet connect/disconnect (WALL-01, WALL-02, WALL-03).
- Plan 2.2: Build read-only dashboard — paste ABI into `lib/contracts.ts as const`, implement `ContractBalance` and `RecipientList` components using `useReadContract`, add `useWaitForTransactionReceipt`-based transaction status banner (DISP-01, DISP-02, DISP-03).

---

## Phase 3: Owner Panel and Demo Polish

**Goal:** Add all owner write flows and harden the UI for a live demo — so Gabriel can walk through deposit, configure, and distribute in front of students without friction or failure.

**Requirements:** OWN-01, OWN-02, OWN-03, OWN-04

### Success Criteria
1. Owner can deposit ETH, add/remove recipients with share percentages, and trigger distribution — all from the UI — with toast/status feedback shown for pending, confirmed, and failed states.
2. The shares input form rejects submission (with a visible error) when the entered percentages do not sum to 100%.
3. A full end-to-end demo run — deposit ETH, set 3 recipients, distribute, verify Basescan — completes without errors on the actual demo hardware and network before the live event.

### Plans
- Plan 3.1: Build owner panel with deposit form, recipient configurator (add/remove rows + share % inputs, client-side sum validation), and distribute button — all using `useWriteContract` + `useWaitForTransactionReceipt` with pending/confirmed/failed feedback (OWN-01, OWN-02, OWN-03, OWN-04).
- Plan 3.2: Demo hardening — add fallback RPC transports, pre-fund demo wallet, run full rehearsal on demo hardware, open Basescan in a second tab as backup, confirm single wallet extension in browser profile.

---

## Requirement Coverage

| Phase | Requirements | Count |
|-------|-------------|-------|
| Phase 1 | CORE-01, CORE-02, CORE-03, CORE-04, CORE-05, CORE-06, SEC-01, SEC-02, SEC-03, SEC-04, SEC-05, TEST-01, TEST-02, TEST-03, TEST-04 | 15 |
| Phase 2 | WALL-01, WALL-02, WALL-03, DISP-01, DISP-02, DISP-03 | 6 |
| Phase 3 | OWN-01, OWN-02, OWN-03, OWN-04 | 4 |
| **Total** | | **25** |

---
*Created: 2026-04-01*
