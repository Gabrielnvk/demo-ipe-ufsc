# Research Summary

> Synthesized from STACK.md, FEATURES.md, ARCHITECTURE.md, and PITFALLS.md.
> Project: ETH Payment Splitter demo for IPE UFSC on Base Mainnet.

---

## Stack Recommendation

| Layer | Choice | Version |
|---|---|---|
| Smart contract | Solidity + Foundry | `0.8.28`, `evm_version = "shanghai"` |
| Security | OpenZeppelin Contracts | `v5.2.0` (Ownable, ReentrancyGuard) |
| Frontend | Next.js App Router | `15.x` + React `19.x` |
| Wallet | RainbowKit + wagmi + viem | `2.2.x` / `2.14.x` / `2.23.x` |
| Chain | Base Mainnet | Chain ID `8453` |
| Query | TanStack React Query | `5.x` (wagmi peer dep) |

Do NOT use: Hardhat, ethers.js, web3.js, OZ v4.x, Pages Router, upgradeable proxies, or the deprecated OZ `PaymentSplitter.sol` (removed in v5).

---

## Table Stakes Features

These are non-negotiable for a functional demo:

1. **PaymentSplitter contract** -- constructor takes `address[] payees` + `uint256[] shares`, stores immutably.
2. **`receive()` payable** -- accept plain ETH transfers.
3. **Pull-based `release(address)`** -- each payee withdraws independently (safer than push).
4. **`releasable(address)` view** -- returns pending claimable ETH per payee; essential for UI.
5. **Events** -- `PaymentReceived`, `PaymentReleased`, `PayeeAdded` for UI reactivity.
6. **Wallet connect** -- RainbowKit on Base, supports MetaMask + WalletConnect.
7. **Split configuration display** -- show all payees, share %, and pending balances.
8. **Claim button per payee** -- one-click `release()` for the connected address.
9. **Input validation** -- shares must sum to 100%, no zero addresses, no duplicates, min 2 payees.
10. **Factory pattern** -- a factory contract that deploys split instances so the audience can create splits live.

---

## Architecture Decision

**Pull over push.** The contract holds ETH; each payee calls `release()` to withdraw. Push distribution would allow any contract recipient to revert and brick the entire distribution.

**Share math (OZ cumulative model):**
```
releasable(account) = (totalReceived * shares[account] / totalShares) - released[account]
```
where `totalReceived = address(this).balance + totalReleased`. This avoids per-deposit rounding by computing cumulative entitlements. Use absolute shares (not basis points) -- most instructive for a live demo.

**Contract structure:**
- `PaymentSplitter.sol` -- core logic with `Ownable` + `ReentrancyGuard`
- `Deploy.s.sol` -- Foundry deploy script, not `forge create`
- Optional: factory with EIP-1167 minimal proxy clones for cheap deployments

**Frontend approach:**
- ABI shared as a TypeScript `as const` constant in `frontend/lib/contracts.ts` (no build tooling needed between projects)
- Read flows: `useReadContract` (no wallet required)
- Write flows: `useWriteContract` + `useWaitForTransactionReceipt`
- Event indexing: direct `getLogs` via viem (no subgraph needed for demo scope)
- Providers component: `'use client'` with mounted-state guard to prevent SSR hydration mismatch

---

## Critical Pitfalls

1. **Reentrancy on `release()`** -- Zero the balance mapping BEFORE the external `call`. Apply `nonReentrant`. Use `call{value: amount}("")`, never `transfer()`/`send()`. This must be correct from day one -- it's Base Mainnet with real ETH.

2. **RainbowKit + Base config failures** (highest demo likelihood) -- WalletConnect Project ID is required in RainbowKit v2 (get from cloud.walletconnect.com). Configure `fallback([...])` transports so the demo survives if the public RPC is rate-limited. Test the chain-switching flow before the demo.

3. **Foundry deployment mistakes** -- Always use `forge script` with `--broadcast --verify`, never `forge create`. Set up the Basescan API key (separate from Etherscan). Use `cast wallet import deployer --interactive` -- never paste private keys in CLI flags (shell history).

4. **Rounding / dust** -- Use the cumulative OZ-style formula to avoid per-transaction rounding. For truly equal 3-way splits (33/33/34), validate shares sum to exactly `totalShares`. Dust in pull pattern stays in the contract and is largely harmless but should be understood.

5. **Live demo failure modes** -- Pre-fund the demo wallet well above needed amounts. Have Basescan open in a second tab. Use a dedicated Chrome profile with only one wallet extension. Practice the exact screen-share setup on demo hardware. The "contract already drained" trap: always send fresh ETH to the splitter as the first visible demo step.

---

## Build Order

### Phase 1: Smart Contract
1. `forge init contracts`
2. Write `PaymentSplitter.sol` (constructor, `receive()`, `release()`, view helpers)
3. Write `PaymentSplitter.t.sol` -- deploy, receive ETH, release correct amounts, revert for non-payee, multiple deposits + partial withdrawals
4. `forge test -vvv`
5. Write `Deploy.s.sol`
6. Deploy to Base Sepolia first, then Base Mainnet with `--broadcast --verify`

### Phase 2: Frontend Scaffold
1. `npx create-next-app@latest frontend --typescript --tailwind --app`
2. Install wagmi, viem, rainbowkit, tanstack/react-query
3. Configure wagmi with Base chain + fallback transports
4. Set up RainbowKit providers (`'use client'`, mounted guard)
5. Paste ABI into `frontend/lib/contracts.ts` as `as const`
6. Build read-only dashboard (ContractInfo + PayeeList with releasable amounts)
7. Add ReleaseButton with `useWriteContract`
8. Full flow test: send ETH to contract -> balances update -> withdraw

### Phase 3: Demo Polish
1. Toast notifications on tx confirmation
2. Loading states and optimistic updates
3. Auto-refresh on events
4. Mobile-responsive layout
5. (Optional) Factory UI to create new splits live with the audience

---

## Key Insight

**The pull pattern is the entire architecture.** Everything else follows from it. It eliminates reentrancy griefing, makes gas costs predictable, and the cumulative share math (`totalReceived * shares / totalShares - released`) avoids per-deposit rounding permanently. Build the contract correctly in Phase 1 and the frontend becomes a straightforward read/write UI layer. The demo lives or dies on whether the wallet config works on the day -- get RainbowKit wired to Base and tested early, not as an afterthought.
