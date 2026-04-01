# Payment Splitter Architecture Research

Research for configurable ETH payment splitter demo (IPE UFSC, Base Mainnet).
Stack: Foundry + Next.js + wagmi + RainbowKit.

---

## Contract Architecture

### Push vs Pull Pattern

**Push pattern** -- the contract automatically forwards ETH to recipients on receive. Problems:
- Any recipient can be a contract that reverts on receive (griefing attack), blocking all payments.
- Unbounded gas costs when iterating over recipients in a single transaction.
- Caller pays gas for everyone else's transfers.

**Pull pattern (recommended)** -- the contract holds ETH and each recipient withdraws their share independently. Benefits:
- No griefing: one failing recipient cannot block others.
- Predictable gas costs per transaction.
- Each recipient pays their own withdrawal gas.
- Standard security pattern endorsed by OpenZeppelin and Consensys.

**Verdict for demo:** Use the pull pattern. It is safer, easier to reason about during a live demo, and matches the industry standard.

### How OpenZeppelin's PaymentSplitter Works

OZ PaymentSplitter (v4.7.0) uses a proportional-shares pull model. Key internals:

**State:**
```
uint256 _totalShares          -- sum of all share weights
uint256 _totalReleased        -- cumulative ETH withdrawn by all payees
mapping(address => uint256) _shares    -- share weight per payee
mapping(address => uint256) _released  -- cumulative ETH withdrawn per payee
address[] _payees              -- ordered list of payee addresses
```

**Core math (`_pendingPayment`):**
```
payment = (totalReceived * shares[account]) / totalShares - alreadyReleased[account]
```
Where `totalReceived = address(this).balance + totalReleased`.

This formula is elegant because it tracks cumulative totals rather than per-deposit accounting. The contract does not need to know about individual deposits -- it computes the difference between what an account is entitled to (proportional to all ETH ever received) and what they have already withdrawn.

**Constructor:** Takes `address[] payees` and `uint256[] shares` arrays, immutable after deployment.

**Key design decisions in OZ:**
- Shares are immutable (set once in constructor, no update function).
- `release(address)` can be called by anyone for any payee (not restricted to the payee themselves).
- Uses `Address.sendValue()` (low-level call with value) instead of `transfer()` to avoid the 2300 gas stipend issue.
- Events: `PayeeAdded`, `PaymentReceived`, `PaymentReleased`.

### Share Calculation Approaches

1. **Absolute shares (OZ approach):** Each payee gets a weight (e.g., 50, 30, 20). Percentage = weight / totalShares. Simple and flexible.
2. **Basis points:** Each payee gets a percentage in bps (e.g., 5000 = 50%). Requires validation that total = 10000.
3. **Equal split:** N recipients, each gets 1/N. Simplest but least flexible.

**For demo:** Absolute shares (OZ-style) -- most instructive, shows the math clearly.

### Enhancements Over OZ for Demo

Since this is a configurable splitter for educational purposes, consider:
- **Owner-configurable payees:** Add `Ownable` and functions to update payees/shares post-deployment (OZ locks them at construction). This makes the demo more interactive.
- **Simpler scope:** ETH-only, skip ERC20 support to keep the contract small and readable.
- **View helpers:** `getPayees()` returns full array, `getReleasable(address)` for UI display.

---

## Frontend Architecture

### Read vs Write Flows

**Read flow (no wallet required):**
- Contract balance (`useBalance` or `useReadContract` on the contract address)
- Payee list and shares (`useReadContract` calls to view functions)
- Releasable amounts per payee (`releasable(address)`)
- Total shares, total released
- These update via polling or `useWatchContractEvent`

**Write flow (wallet required):**
- `release(address)` -- withdraw funds for a specific payee
- Deployment of new splitter instances (if using a factory pattern)
- These use `useWriteContract` from wagmi, confirmed via `useWaitForTransactionReceipt`

### Component Structure

```
app/
  layout.tsx            -- RainbowKit + wagmi providers
  page.tsx              -- Main splitter dashboard

components/
  providers.tsx         -- WagmiConfig + QueryClient + RainbowKit
  ContractInfo.tsx      -- Shows balance, total shares, total released (read-only)
  PayeeList.tsx         -- Table of payees with shares and releasable amounts
  ReleaseButton.tsx     -- Per-payee withdraw action (write)
  ConnectButton.tsx     -- RainbowKit connect button wrapper
  DeploySplitter.tsx    -- (Optional) Form to deploy new splitter with payees/shares
```

### wagmi + RainbowKit Setup

- `createConfig` with Base chain, public + wallet connectors
- RainbowKit for connect modal (handles Base chain switching automatically)
- Contract ABI imported as a typed constant for full type safety with wagmi v2
- Use `useReadContract` (replaces old `useContractRead`) for all view calls
- Use `useWriteContract` + `useWaitForTransactionReceipt` for mutations

---

## Data Flow

### End-to-End Lifecycle

```
1. DEPLOY
   Owner deploys PaymentSplitter(payees[], shares[])
   -> Constructor stores payees/shares immutably
   -> Contract is live at an address on Base

2. RECEIVE ETH
   Anyone sends ETH to the contract address (plain transfer or via receive())
   -> Contract balance increases
   -> PaymentReceived event emitted
   -> Frontend detects balance change via polling/events

3. CHECK ENTITLEMENTS (read-only)
   Frontend calls releasable(payeeAddress) for each payee
   -> Returns: (totalReceived * shares[payee]) / totalShares - released[payee]
   -> Displayed in the PayeeList component

4. WITHDRAW (pull)
   Payee (or anyone) calls release(payeeAddress)
   -> Contract computes payment via releasable()
   -> Updates _totalReleased and _released[payee]
   -> Sends ETH via low-level call
   -> PaymentReleased event emitted
   -> Frontend updates balances and released amounts

5. REPEAT
   More ETH arrives -> entitlements grow -> payees withdraw again
```

### Event-Driven Updates

```
PaymentReceived(from, amount)   -> refresh contract balance + all releasable amounts
PaymentReleased(to, amount)     -> refresh released[to] + contract balance
PayeeAdded(account, shares)     -> refresh payee list (only during deploy or if configurable)
```

---

## Component Boundaries

### On-Chain (Smart Contract)

| Responsibility | Why On-Chain |
|---|---|
| Store payees and share weights | Source of truth, immutable/auditable |
| Hold ETH balance | Custody requires on-chain |
| Calculate entitlements (`_pendingPayment`) | Must be trustless, verifiable |
| Execute withdrawals (`release`) | Must be atomic with balance update |
| Emit events | Indexing, transparency |

### Off-Chain (Frontend)

| Responsibility | Why Off-Chain |
|---|---|
| Display payee list, shares, balances | Presentation layer |
| Wallet connection + chain switching | UX concern |
| Transaction submission + confirmation UI | UX concern |
| Format wei to ETH for display | Presentation |
| Deploy form (collect payees/shares input) | Data collection before on-chain action |
| ENS/address resolution | Optional UX enhancement |

### What Does NOT Belong On-Chain

- Percentage display (compute from shares/totalShares in frontend)
- Historical payment logs (read from events via getLogs or a subgraph)
- Input validation for deploy form (validate in frontend, contract has require guards as backup)
- Notification when funds arrive (use event listeners off-chain)

---

## Build Order

Recommended sequence for the live demo, structured for incremental progress:

### Phase 1: Smart Contract (Foundry)

```
1. forge init contracts
2. Write PaymentSplitter.sol
   - Constructor(payees[], shares[])
   - receive() external payable
   - release(address payable)
   - View functions: shares(), released(), releasable(), totalShares(), payee(), getPayees()
3. Write PaymentSplitter.t.sol
   - Test deployment with payees/shares
   - Test receiving ETH
   - Test release calculates correct amounts
   - Test release reverts for non-payee
   - Test multiple deposits + partial withdrawals
4. forge test
5. Write deploy script (Deploy.s.sol)
6. Deploy to Base mainnet:
   forge script script/Deploy.s.sol --rpc-url base --broadcast --verify
```

### Phase 2: Frontend Scaffold (Next.js)

```
1. npx create-next-app@latest frontend --typescript --tailwind --app
2. Install: wagmi viem @rainbow-me/rainbowkit @tanstack/react-query
3. Configure wagmi with Base chain
4. Set up RainbowKit provider in layout.tsx
5. Import contract ABI + deployed address
6. Build read-only dashboard (ContractInfo + PayeeList)
7. Add ReleaseButton with useWriteContract
8. Test full flow: send ETH to contract -> see balances update -> withdraw
```

### Phase 3: Polish for Demo

```
1. Toast notifications on tx confirmation
2. Loading states during tx pending
3. Auto-refresh after events
4. Mobile-responsive layout
5. (Optional) Factory pattern for deploying new splitters from the UI
```

### Monorepo Structure

```
demo-ipe-ufsc/
  contracts/                 -- Foundry project
    src/
      PaymentSplitter.sol
    test/
      PaymentSplitter.t.sol
    script/
      Deploy.s.sol
    foundry.toml
  frontend/                  -- Next.js project
    app/
      layout.tsx
      page.tsx
    components/
    lib/
      contracts.ts           -- ABI + address constants
    package.json
    next.config.js
  .planning/                 -- Architecture docs (this file)
```

### ABI Sharing Strategy

The ABI must flow from Foundry compilation output to the frontend. Options:

1. **Copy JSON artifact (simplest, recommended for demo):**
   After `forge build`, copy `contracts/out/PaymentSplitter.sol/PaymentSplitter.json` to `frontend/lib/abi/`. Extract just the `abi` field. This is explicit and easy to explain in a live demo.

2. **TypeScript const assertion:**
   Define the ABI as `const abi = [...] as const` in `frontend/lib/contracts.ts`. wagmi v2 infers full types from `as const` ABIs. Best DX, and the ABI is version-controlled with the frontend.

3. **Symlink or post-build script:**
   A script in `package.json` that copies the ABI after each `forge build`. More automated but adds complexity.

**Recommended for demo:** Option 2 (TypeScript const). Paste the ABI directly into a `contracts.ts` file alongside the deployed address. It is self-contained, fully typed, and requires zero build tooling between the two projects.

```typescript
// frontend/lib/contracts.ts
export const PAYMENT_SPLITTER_ADDRESS = "0x..." as const;

export const PAYMENT_SPLITTER_ABI = [
  // ... paste ABI from forge inspect PaymentSplitter abi
] as const;
```

Then in components:
```typescript
import { PAYMENT_SPLITTER_ABI, PAYMENT_SPLITTER_ADDRESS } from "@/lib/contracts";

const { data } = useReadContract({
  address: PAYMENT_SPLITTER_ADDRESS,
  abi: PAYMENT_SPLITTER_ABI,
  functionName: "totalShares",
});
```
