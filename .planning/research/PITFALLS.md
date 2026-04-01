# Payment Splitter Pitfalls Research

Research for the configurable ETH payment splitter demo at IPE UFSC on Base Mainnet.

---

## 1. Reentrancy on ETH Transfers

### Description

When a contract sends ETH via `call{value: amount}("")`, the recipient can be a contract with a `receive()` or `fallback()` function that calls back into the splitter before the first transfer completes. In a push-based splitter (where the contract sends ETH to all recipients in a loop), a malicious recipient could re-enter `distribute()` and drain funds.

The pull/withdraw pattern chosen for this project (PROJECT.md: "Pull pattern over push") largely neutralizes this, but the `withdraw()` function itself must still follow checks-effects-interactions: update the recipient's balance to zero **before** sending ETH.

### Warning Signs

- State updates (balance zeroing) happen after the external `call`.
- Using `transfer()` or `send()` instead of `call()` — these have a 2300 gas stipend that can break with EIP-3074 or future gas repricing on L2s.
- No `ReentrancyGuard` on the withdraw function.

### Prevention Strategy

1. Use OpenZeppelin `ReentrancyGuard` on `withdraw()` — belt and suspenders.
2. Follow checks-effects-interactions strictly: zero the balance mapping, then send.
3. Use `call{value: amount}("")` (not `transfer`/`send`) but always check the return value.
4. Emit events after state changes, before the external call if possible.

```solidity
// Correct pattern
function withdraw() external nonReentrant {
    uint256 amount = balances[msg.sender];
    require(amount > 0, "Nothing to withdraw");
    balances[msg.sender] = 0;          // effect BEFORE interaction
    (bool success, ) = msg.sender.call{value: amount}("");
    require(success, "Transfer failed");
}
```

### Which Phase Should Address It

**Smart contract implementation phase.** Must be correct from the first deployment since this is Base Mainnet with real ETH.

---

## 2. Rounding Errors and Dust/Remainder Handling

### Description

Solidity has no floating point. If shares are expressed as percentages (e.g., 33%, 33%, 34%) and incoming ETH is 1 wei, integer division `(1 * 33) / 100 = 0` loses the entire amount. Even with larger amounts, repeated division leaves "dust" — unaccounted wei stuck in the contract forever.

Example: 1 ETH split 3 ways at 33.33% each:
- Each gets `1e18 * 3333 / 10000 = 333300000000000000`
- Total distributed: `999900000000000000`
- Dust lost: `100000000000000` (0.0001 ETH)

Over many transactions on mainnet, this dust accumulates.

### Warning Signs

- Shares that don't sum to exactly the denominator (e.g., 3333 + 3333 + 3334 = 10000 is fine; 3333 + 3333 + 3333 = 9999 is not).
- No explicit handling of the remainder after distributing to N-1 recipients.
- Using percentages (0-100) instead of basis points (0-10000) or shares — lower precision means more dust.

### Prevention Strategy

1. Use a shares-based system (like OpenZeppelin PaymentSplitter) rather than percentages: each recipient has N shares out of totalShares. This avoids needing shares to sum to a fixed number.
2. Give the remainder (dust) to the last recipient, or to the contract owner, or leave it claimable.
3. Validate that shares sum correctly in the setter function — `require(totalShares > 0)`.
4. For the pull pattern: calculate each recipient's entitlement as `(totalReceived * shares[recipient] / totalShares) - alreadyReleased[recipient]`. This is the OpenZeppelin approach and avoids per-transaction rounding by computing cumulative entitlements.

```solidity
// OpenZeppelin-style cumulative calculation
function releasable(address account) public view returns (uint256) {
    uint256 totalReceived = address(this).balance + totalReleased;
    uint256 entitlement = (totalReceived * shares[account]) / totalShares;
    return entitlement - released[account];
}
```

### Which Phase Should Address It

**Smart contract design and implementation phase.** The share model (basis points vs. shares) is an architectural decision. Tests should verify dust is accounted for.

---

## 3. Gas Limit Issues with Too Many Recipients

### Description

If any function iterates over all recipients in a single transaction (e.g., to push-distribute ETH, or to validate shares sum), the gas cost scales linearly with the number of recipients. On Base, gas is cheap but blocks still have limits. More practically, a function that loops over 100+ recipients could hit the block gas limit or make the function too expensive.

With the pull pattern, the main risk shifts to any admin function that loops over all recipients (e.g., to reset shares, validate totals, or emit events).

### Warning Signs

- Unbounded loops over a dynamic array of recipients.
- `setRecipients()` function that deletes the old array and repopulates it.
- Any function that must touch every recipient's storage slot in a single tx.

### Prevention Strategy

1. Pull pattern eliminates the need to loop during distribution — each user withdraws individually. This is already planned.
2. For owner configuration: accept a fixed-size batch, or set recipients one at a time.
3. Set a reasonable maximum recipient count (e.g., `MAX_RECIPIENTS = 10`). For a university demo, this is plenty and prevents griefing.
4. Avoid deleting entire arrays — it costs gas proportional to array length. Use a mapping + counter pattern instead.

### Which Phase Should Address It

**Smart contract implementation phase.** The `MAX_RECIPIENTS` constant should be defined early. For a demo, 10 is generous.

---

## 4. Failed ETH Transfers to Contracts Without `receive()`

### Description

When a recipient address is a contract that lacks a `receive()` or `fallback()` function, ETH transfers to it will revert. In a push model, this blocks distribution to everyone. In the pull model (our approach), only that specific recipient's `withdraw()` call fails — but the recipient can never claim their funds, which are stuck.

This is less critical for a demo (recipients will be EOAs), but worth handling correctly since the contract is on mainnet.

### Warning Signs

- Using `transfer()` which reverts on failure and provides only 2300 gas.
- No fallback mechanism for stuck funds.
- Recipient addresses not validated as EOAs (though this is intentionally not required for a general-purpose splitter).

### Prevention Strategy

1. Pull pattern already isolates the problem — one stuck recipient doesn't block others.
2. Use `call{value: amount}("")` and check the boolean return. Revert with a clear error message.
3. Accept that contract recipients without `receive()` simply cannot claim. This is their problem, not the splitter's.
4. For the demo: only configure EOA addresses as recipients. Mention in the presentation that contract recipients need `receive()`.

### Which Phase Should Address It

**Smart contract implementation phase** for the safe transfer pattern. **Demo preparation phase** for ensuring configured addresses are EOAs.

---

## 5. Front-Running Risks for Configurable Splits

### Description

If the owner submits a transaction to change recipient shares, and a user simultaneously sends ETH to the splitter, a miner/sequencer could order these transactions adversarially. On Base, the sequencer is centralized (Coinbase-operated), so traditional MEV front-running is less of a concern than on Ethereum L1, but it's not zero-risk.

Scenario: Owner changes Alice's share from 50% to 10%. A large ETH payment arrives. If the payment is processed before the share change, Alice gets 50%. If after, she gets 10%. The ordering matters.

With the cumulative pull pattern (OpenZeppelin style), this is largely mitigated: shares apply to the total received balance, and changing shares retroactively changes entitlements for all past deposits too. This can be a feature or a bug depending on intent.

### Warning Signs

- Share changes take effect immediately with no timelock or notice period.
- Using a per-transaction distribution model where share changes create a discontinuity.
- No events emitted when shares change (harder to audit after the fact).

### Prevention Strategy

1. The cumulative pull pattern means share changes apply retroactively. Document this behavior clearly.
2. Alternatively, "snapshot" the balance before changing shares: force all recipients to withdraw (or record their entitlements) before shares are updated.
3. For the demo: this is acceptable complexity. Just ensure the owner understands that changing shares affects unclaimed past deposits too.
4. Emit `SharesUpdated` events so the UI and students can see the configuration changes on-chain.

### Which Phase Should Address It

**Smart contract design phase** for deciding on the snapshot vs. retroactive model. **Frontend phase** for showing clear share-change UX. Can be discussed during the live demo as a "what happens if" teaching moment.

---

## 6. Common Foundry Deployment Mistakes on Base

### Description

Foundry deployment to Base has several specific pitfalls that differ from deploying to Ethereum L1.

### Warning Signs

- Using `forge create` instead of `forge script` — scripts are more reproducible and debuggable.
- Missing `--rpc-url` or using the wrong RPC endpoint.
- Not setting `--broadcast` flag (dry run vs. actual deployment).
- Forgetting `--verify` or using the wrong Basescan API key.
- Not setting the gas price / priority fee appropriately for Base.
- Private key management: pasting raw private keys in CLI flags that end up in shell history.

### Prevention Strategy

1. **Use `forge script` with a deployment script**, not `forge create`. Example:
   ```bash
   forge script script/Deploy.s.sol:DeployPaymentSplitter \
     --rpc-url $BASE_RPC_URL \
     --broadcast \
     --verify \
     --etherscan-api-key $BASESCAN_API_KEY
   ```
2. **RPC URL**: Use a reliable Base Mainnet RPC — Alchemy, Infura, or the public `https://mainnet.base.org`. Set it in `foundry.toml`:
   ```toml
   [rpc_endpoints]
   base = "${BASE_RPC_URL}"
   ```
3. **Private key management**: Use `--account` with Foundry's encrypted keystore, or `--ledger`, never `--private-key` in the command line. At minimum use environment variables.
   ```bash
   cast wallet import deployer --interactive
   forge script ... --account deployer
   ```
4. **Verification**: Basescan (basescan.org) requires a separate API key from Etherscan. Set in `foundry.toml`:
   ```toml
   [etherscan]
   base = { key = "${BASESCAN_API_KEY}", url = "https://api.basescan.org/api" }
   ```
5. **Gas on Base**: Base uses EIP-1559. The L1 data fee is separate and handled automatically. No need to manually set gas prices in most cases, but set a reasonable `--gas-estimate-multiplier` (e.g., 130) for safety.
6. **Dry run first**: Always run without `--broadcast` first to catch errors before spending gas.
7. **Chain ID**: Base Mainnet is 8453. Verify this is set correctly if hardcoding anywhere.

### Which Phase Should Address It

**Deployment/infrastructure phase.** Set up the `foundry.toml`, deployment script, and keystore before the demo day. Do a full dry-run deployment to Base the day before.

---

## 7. RainbowKit + Base Configuration Gotchas

### Description

RainbowKit v2 with wagmi v2 and viem uses a chain-based configuration model. Base must be explicitly configured, and several common mistakes break the wallet connection or transaction flow.

### Warning Signs

- Wallet connects but shows wrong network.
- Transactions fail silently or wallet prompts for wrong chain.
- WalletConnect modal doesn't appear or shows "no wallets found".
- Build errors related to SSR/hydration with Next.js.

### Prevention Strategy

1. **Chain configuration**: Import Base from wagmi/viem chains and include it in the config:
   ```typescript
   import { base } from 'wagmi/chains';
   import { getDefaultConfig } from '@rainbow-me/rainbowkit';

   const config = getDefaultConfig({
     appName: 'Payment Splitter Demo',
     projectId: WALLETCONNECT_PROJECT_ID, // Required! Get from cloud.walletconnect.com
     chains: [base],
   });
   ```

2. **WalletConnect Project ID**: This is **required** in RainbowKit v2. Without it, WalletConnect-based wallets won't work. Register at cloud.walletconnect.com (free). Store in `.env.local`, never commit it.

3. **RPC Provider**: RainbowKit v2 uses wagmi v2's built-in transports. For Base, the default public transport works but is rate-limited. Configure a dedicated RPC:
   ```typescript
   import { http } from 'wagmi';

   const config = getDefaultConfig({
     chains: [base],
     transports: {
       [base.id]: http('https://base-mainnet.g.alchemy.com/v2/YOUR_KEY'),
     },
   });
   ```

4. **Next.js SSR hydration**: Wrap the app with wagmi/RainbowKit providers correctly. Use `'use client'` directive on the providers component. Common fix for hydration mismatch:
   ```typescript
   const [mounted, setMounted] = useState(false);
   useEffect(() => setMounted(true), []);
   if (!mounted) return null;
   ```

5. **Chain switching**: Add `<RainbowKitProvider>` and use the built-in chain switcher. If the user is on the wrong network, RainbowKit will prompt them to switch. Test this flow before the demo.

6. **Coinbase Wallet**: Since Base is built by Coinbase, Coinbase Wallet works natively. Include it in the wallet list. For the demo audience, MetaMask is more recognizable — support both.

### Which Phase Should Address It

**Frontend implementation phase.** Get the wallet connection working and tested on Base before building any contract interaction UI.

---

## 8. Live Demo Failure Modes

### Description

Live demos at universities fail for predictable reasons. On-chain demos have additional failure modes because transactions are irreversible and network-dependent.

### Warning Signs (Pre-Demo Checklist Failures)

- "It worked on my machine" syndrome — untested on the actual demo hardware/network.
- No fallback plan when a transaction takes too long.
- Audience sees a raw error message with no explanation.

### Prevention Strategy

#### Wallet Not Connected
- **Problem**: Clicking "Send ETH" without connecting wallet shows a cryptic error or nothing happens.
- **Fix**: Disable action buttons when wallet is not connected. Show a clear "Connect Wallet" prompt. Use RainbowKit's `ConnectButton` component prominently.
- **Demo tip**: Connect the wallet before the audience arrives. Have the browser pre-loaded.

#### Insufficient Gas / Insufficient ETH
- **Problem**: Demo wallet doesn't have enough ETH for the transaction + gas.
- **Fix**: Pre-fund the demo wallet with more ETH than needed (0.01 ETH for gas + whatever amount you'll demo splitting). Check the balance before the demo.
- **Base advantage**: Gas on Base is very cheap (fractions of a cent), so this is less likely to be an issue than on L1.

#### Transaction Stuck / Pending
- **Problem**: Transaction submitted but not confirmed. Audience sees a spinner for 30+ seconds.
- **Fix**: Base has 2-second block times, so transactions should confirm quickly. If stuck:
  - Check Basescan for the tx status.
  - Have a pre-confirmed transaction ready to show as a backup.
  - Set gas price slightly above Base's minimum to avoid being stuck.
- **Demo tip**: Have Basescan open in another tab to show the transaction in real-time. This is itself educational.

#### Wrong Network
- **Problem**: Wallet is connected to Ethereum mainnet or a testnet instead of Base.
- **Fix**: The frontend should detect the wrong chain and prompt switching. RainbowKit handles this automatically if configured correctly (see Pitfall 7).
- **Demo tip**: Verify the network indicator before starting the demo.

#### RPC Node Down or Rate-Limited
- **Problem**: Public RPC endpoints can go down or rate-limit during peak hours.
- **Fix**: Configure a fallback RPC. Use both a paid provider (Alchemy/Infura) and the public Base RPC as backup:
  ```typescript
  transports: {
    [base.id]: fallback([
      http('https://base-mainnet.g.alchemy.com/v2/KEY'),
      http('https://mainnet.base.org'),
    ]),
  }
  ```

#### Contract Already Drained / State Changed
- **Problem**: You demo the splitter but all ETH was already withdrawn in a test run.
- **Fix**: Send fresh ETH to the splitter as the first demo step. Script this so it's one click.

#### Browser Extension Conflicts
- **Problem**: Multiple wallet extensions fight over `window.ethereum`.
- **Fix**: Use only one wallet extension in the demo browser. Use a clean browser profile dedicated to the demo.
- **Demo tip**: Set up a dedicated Chrome profile with only MetaMask installed.

#### Screen Sharing Issues
- **Problem**: Wallet pop-ups appear behind the shared screen, or MetaMask opens in a separate window the audience can't see.
- **Fix**: Practice the exact screen-sharing setup beforehand. On macOS, share the entire screen (not just the browser window) so wallet pop-ups are visible.

### Which Phase Should Address It

**Demo preparation phase (final phase).** Create a pre-demo checklist. Run through the entire demo flow at least twice on the actual hardware and network the day before.

---

## Summary Matrix

| Pitfall | Severity | Likelihood | Phase |
|---------|----------|------------|-------|
| Reentrancy | Critical | Low (pull pattern) | Contract implementation |
| Rounding/dust | Medium | High | Contract design + implementation |
| Gas limits (many recipients) | Low | Low (capped) | Contract implementation |
| Failed transfers to contracts | Medium | Low (EOA recipients) | Contract implementation |
| Front-running share changes | Low | Low (Base sequencer) | Contract design |
| Foundry deployment mistakes | High | Medium | Deployment/infra |
| RainbowKit + Base config | High | High | Frontend implementation |
| Live demo failures | High | Medium-High | Demo preparation |

---

*Researched 2026-04-01 for demo-ipe-ufsc project.*
