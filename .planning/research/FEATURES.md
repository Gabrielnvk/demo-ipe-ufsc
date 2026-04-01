# Payment Splitter dApp -- Feature Research

> Context: Configurable ETH payment splitter, educational demo for IPE UFSC on Base Mainnet.
> Research compiled from OpenZeppelin contracts, 0xSplits, Sablier, Mirror Splits, and general dApp UX patterns.

---

## OpenZeppelin PaymentSplitter -- What It Does and Doesn't Do

### What it does
- Accepts ETH (and ERC-20 via `release(IERC20, address)`) sent to the contract
- Splits incoming payments among a fixed list of payees according to immutable shares
- Uses a **pull pattern** -- each payee calls `release()` to withdraw their accumulated portion
- Tracks `totalReleased` and per-payee `released` amounts to compute owed balance
- Emits `PayeeAdded` and `PaymentReleased` events
- Constructor takes `address[] payees` and `uint256[] shares`

### What it does NOT do
- **No reconfiguration** -- payees and shares are set once at deploy, never changed
- **No factory** -- each split requires deploying a new contract (no clones/minimal proxies out of the box)
- **No UI** -- it is a raw Solidity building block
- **No multi-token awareness** -- handles one ERC-20 at a time, no batch claims
- **No fee mechanism** -- no protocol fee or admin fee
- **No on-chain metadata** -- no split name, description, or grouping
- **No push distribution** -- no `distributeAll()` function to push to all payees at once
- **No percentage display** -- shares are raw uint256 values, not normalized to 100%
- **No removal of payees** -- once added, a payee exists forever

### Key design choice: Pull vs Push
OZ chose pull (payees withdraw) over push (contract distributes). This is safer because push can fail if a payee is a contract that reverts, bricking the entire distribution.

---

## Table Stakes (Must-Have for a Functional Demo)

| # | Feature | Complexity | Notes |
|---|---------|-----------|-------|
| 1 | **Create a split with N payees + percentage shares** | Low | Core contract. Keep percentages as basis points (10000 = 100%) for precision. |
| 2 | **Receive ETH via `receive()` / `fallback()`** | Low | Contract must accept plain ETH transfers. |
| 3 | **Pull-based withdrawal per payee** | Low | Each payee calls `release()` to claim their share. Safer than push. |
| 4 | **View pending balance per payee** | Low | Read-only function: how much ETH is owed but unclaimed. Essential for UI. |
| 5 | **Event emission on create, deposit, release** | Low | Required for indexing and UI reactivity. |
| 6 | **Connect wallet (wagmi/viem on Base)** | Low | Standard Web3 UX. Must support MetaMask + WalletConnect at minimum. |
| 7 | **Display split configuration** | Low | Show all payees, their share %, and pending balances. |
| 8 | **Claim/release button per payee** | Low | One-click withdrawal for the connected address. |
| 9 | **Factory pattern (create multiple splits)** | Medium | A single factory contract that deploys splits via `CREATE2` or minimal proxies (EIP-1167 clones). Critical for a demo -- you want the audience to create their own splits live. |
| 10 | **Input validation** | Low | Shares must sum to 100%. No zero addresses. No duplicate payees. At least 2 payees. |

---

## Differentiators (Nice-to-Have)

| # | Feature | Complexity | Why it's interesting for a demo |
|---|---------|-----------|-------------------------------|
| 1 | **Mutable splits (owner can reconfigure)** | Medium | Shows governance patterns. Add an `updateSplit()` with access control. Not in OZ's version. |
| 2 | **Push distribution (`distributeAll()`)** | Medium | Owner or anyone can trigger distribution to all payees in one tx. Needs gas considerations and reentrancy guards. Good teaching moment. |
| 3 | **ERC-20 support** | Medium | Accept USDC/DAI on Base, not just ETH. Adds `release(token, payee)` like OZ but with a token selector in UI. |
| 4 | **Split metadata (name, description)** | Low | Store on-chain or as event. Makes the UI richer and splits identifiable. |
| 5 | **Minimal proxy clones (EIP-1167)** | Medium | Dramatically cheaper deployment (~$0.01 vs $2+ on Base). Great for teaching gas optimization. |
| 6 | **Split preview / dry-run calculator** | Low (UI only) | Before creating a split, show "If 1 ETH arrives, Alice gets 0.6 ETH, Bob gets 0.4 ETH". Pure frontend. |
| 7 | **ENS / Basenames resolution** | Low-Medium | Display human-readable names instead of hex addresses. Good UX polish. |
| 8 | **Share link / QR code for the split** | Low (UI only) | Generate a URL like `app.com/split/0x...` that anyone can send ETH to. |
| 9 | **Transaction history** | Medium | Show past deposits and withdrawals via event indexing (subgraph or viem logs). |
| 10 | **Batch claim across multiple splits** | Medium-High | If a payee is in 3 splits, claim all at once. Requires multicall or a helper contract. |

---

## Anti-Features (Deliberately Do NOT Build)

| # | Anti-Feature | Why to avoid |
|---|-------------|-------------|
| 1 | **Upgradeable proxies (UUPS/Transparent)** | Overkill for a demo. Adds complexity that distracts from the core lesson. Splits should be immutable or simply redeployable. |
| 2 | **Protocol fee / revenue model** | This is educational, not a business. A fee adds a trust assumption and complicates the code. |
| 3 | **Governance / DAO voting on splits** | Scope creep. Mutable splits with an owner are enough to show the concept. |
| 4 | **Streaming payments (Sablier-style)** | Entirely different primitive. Payment splitting != payment streaming. |
| 5 | **NFT-gated access or token-weighted shares** | Cool but too far from the core concept. Keep shares as simple percentages. |
| 6 | **Cross-chain splits** | Way beyond demo scope. Stay on Base only. |
| 7 | **Off-chain signature-based creation (EIP-712)** | Unnecessary complexity. Just use on-chain tx from the factory. |
| 8 | **Complex access control (roles, multisig)** | Use simple `Ownable` if mutability is needed. AccessControl/AccessManager is overkill. |
| 9 | **Gas sponsorship / paymasters (ERC-4337)** | Interesting but a separate topic entirely. Don't conflate it with splitting. |
| 10 | **Automated distribution on receive** | Auto-forwarding ETH on `receive()` is gas-expensive and can fail with contract payees. The pull pattern exists for a reason. |

---

## Reference Products

### 0xSplits (splits.org)
- **Architecture**: Immutable split contracts deployed via factory. Uses a "waterfall" model where funds flow through a splitter to recipients. V2 uses minimal proxies.
- **Key innovation**: Splits are immutable by default but can be made mutable with a controller address. Incentivized distribution -- anyone can call `distribute()` and earn a small bounty.
- **Token support**: ETH + any ERC-20.
- **Fees**: 0% protocol fee on the core split. Fees exist on some auxiliary products (swapper, etc.).
- **UI**: Clean dashboard showing all splits you're a member of, pending balances, one-click claim. Supports Mainnet, Optimism, Base, Arbitrum, Zora, Polygon.
- **Relevant for demo**: Their immutable-by-default + optional controller pattern is elegant. The factory + minimal proxy pattern is the gold standard.

### Sablier (sablier.com)
- **Not a splitter** -- it is a token streaming protocol (continuous payments over time).
- **Relevant overlap**: Sablier shows how to build a polished DeFi UI with real-time balance updates. Their "stream" visualization (progress bar of tokens flowing) is inspiring for UX.
- **Lesson for demo**: Sablier is what NOT to build -- streaming is a different primitive. But their UI patterns (connect wallet -> see your streams -> claim) map directly to a splitter flow.

### Mirror Splits (mirror.xyz)
- **Context**: Mirror (writing platform) let creators attach a split to their posts/NFT drops so revenue automatically distributes to collaborators.
- **Architecture**: Used 0xSplits under the hood for the actual splitting logic.
- **Key insight**: Splits were configured at content-creation time and attached to NFT sale proceeds. The split address was the royalty recipient.
- **Relevant for demo**: Shows that splits are composable primitives -- they work as recipients for other contracts (NFT sales, protocol fees, etc.). A split address is just an address.
- **Lesson**: Keep the split contract simple so it can be a building block.

### Comparison Matrix

| Feature | OZ PaymentSplitter | 0xSplits | Mirror Splits | Demo Target |
|---------|-------------------|----------|--------------|-------------|
| Factory | No | Yes (clones) | Via 0xSplits | Yes |
| Mutable | No | Optional (controller) | No | Optional |
| Push distribution | No | Yes (incentivized) | Via 0xSplits | Nice-to-have |
| ERC-20 | Yes (manual) | Yes | Yes | Nice-to-have |
| On-chain metadata | No | No | No | Nice-to-have |
| Gas-optimized deploy | No | Yes (EIP-1167) | Yes | Yes |
| UI | No | Yes (dashboard) | Embedded in Mirror | Yes |

---

## UI Expectations

### What users expect when interacting with a payment splitter

**Creation Flow**
| Step | UX Element | Complexity | Notes |
|------|-----------|-----------|-------|
| 1 | Add payee rows (address + percentage) | Low | Dynamic form with + / - buttons. Start with 2 rows. |
| 2 | Percentage validation bar | Low | Visual indicator showing total allocation. Highlight red if != 100%. |
| 3 | Optional: split name / label | Low | Text input, stored as event or on-chain string. |
| 4 | Preview before deploy | Low | Summary card: "Alice 60%, Bob 40%". Show estimated gas cost. |
| 5 | Deploy transaction + confirmation | Low | Standard tx flow: submit -> pending -> confirmed. Show the new split address. |

**Dashboard Flow**
| Step | UX Element | Complexity | Notes |
|------|-----------|-----------|-------|
| 1 | List of splits I'm part of | Medium | Requires indexing events from factory. Filter by connected wallet. |
| 2 | Split detail view | Low | Show all payees, shares, total received, pending per payee. |
| 3 | Claim / release button | Low | Single button, disabled if pending = 0. Show amount before clicking. |
| 4 | Deposit interface (send ETH to split) | Low | Simple "Send ETH" input + button. Or just display the split address for external sends. |
| 5 | Transaction history | Medium | List of deposits and withdrawals with timestamps. Requires event parsing. |

**Polish Details**
- **Address display**: Truncated (0x1234...abcd) with copy button. ENS/Basename if available.
- **Network badge**: Show "Base" prominently so students know which network.
- **Mobile responsive**: University demo may involve students on phones.
- **Loading states**: Skeleton loaders while fetching on-chain data. Optimistic updates after tx.
- **Error handling**: Clear messages for common failures (insufficient gas, wrong network, tx reverted).
- **Shareable link**: Each split should have a permalink that others can visit to deposit.

**Minimal Viable UI Stack for Base**
- Framework: Next.js or Vite + React
- Wallet: wagmi v2 + viem + ConnectKit or RainbowKit
- Styling: Tailwind CSS (fast iteration for a demo)
- Chain config: Base Mainnet (chain ID 8453), with Base Sepolia for testing
- Indexing: Direct `getLogs` via viem for simplicity (no subgraph needed for a demo)

---

## Complexity Summary for Demo Scoping

**Minimum Viable Demo (1-2 days)**
- Solidity: Factory + PaymentSplitter clone (OZ-based, immutable shares)
- UI: Create split form + split detail page with claim button
- Stack: Foundry + Vite/React + wagmi + Tailwind on Base

**Enhanced Demo (3-5 days)**
- Add: Mutable splits, ERC-20 support, push distribution
- Add: Dashboard listing your splits, transaction history
- Add: Split preview calculator, share links

**Over-engineered (avoid)**
- Streaming, cross-chain, governance, upgradeable proxies, gas sponsorship
