# Stack Research: ETH Payment Splitter dApp on Base Mainnet

> Research date: 2025-04-01
> Context: Educational demo for IPE UFSC university
> Note: Versions based on knowledge cutoff May 2025. Verify latest patch versions
> before `npm install` / `forge install` by checking npm and GitHub releases.

---

## Overview

A configurable ETH payment splitter that accepts ETH, stores split
configurations (recipient addresses + percentage shares), and allows the owner
to update splits. The contract forwards ETH to recipients according to the
configured percentages. The frontend lets the owner manage splits and anyone
can view the current configuration.

Architecture: **Foundry monorepo** (contracts) + **Next.js App Router** (frontend)
deployed to **Base Mainnet** (Chain ID 8453).

---

## Core Stack

| Layer        | Technology                | Role                                  |
| ------------ | ------------------------- | ------------------------------------- |
| Smart Contract | Solidity + Foundry       | Payment splitter logic, tests, deploy |
| Security     | OpenZeppelin Contracts    | Ownable, ReentrancyGuard              |
| Frontend     | Next.js (App Router)      | UI, server components                 |
| Wallet       | RainbowKit + wagmi + viem | Wallet connection, tx signing, reads  |
| Chain        | Base Mainnet              | L2 deployment target (OP Stack)       |

---

## Dependencies (with versions)

### Smart Contracts (Foundry / Solidity)

| Dependency                | Version       | Confidence | Notes                                    |
| ------------------------- | ------------- | ---------- | ---------------------------------------- |
| **Solidity compiler**     | `0.8.28`      | HIGH       | Latest stable 0.8.x; full Base/EVM compat. Base runs Bedrock (OP Stack) which supports Shanghai EVM. Do NOT use 0.8.29+ unless verified. |
| **Foundry (forge, cast, anvil)** | Latest via `foundryup` | HIGH | Rolling release; always run `foundryup` before starting. As of early 2025 this is the 2024.x nightly series. |
| **OpenZeppelin Contracts** | `5.2.0`      | MEDIUM     | v5.x is the current major line (released late 2023, iterated through 2024-2025). Pin to exact tag: `forge install OpenZeppelin/openzeppelin-contracts@v5.2.0`. May be 5.3.x by now -- check GitHub releases. |
| **forge-std**             | `1.9.x`       | HIGH       | Ships with `forge init`; used for Test, Script, console.log. |

### Frontend (Node.js / TypeScript)

| Dependency                     | Version   | Confidence | Notes                                    |
| ------------------------------ | --------- | ---------- | ---------------------------------------- |
| **Next.js**                    | `15.x`    | HIGH       | 15.0 released Oct 2024. Use latest 15.x patch. App Router is default. |
| **React**                      | `19.x`    | HIGH       | Required by Next.js 15. React 19 stable shipped Dec 2024. |
| **wagmi**                      | `2.14.x`  | MEDIUM     | wagmi v2 is the current major line. Pin to latest 2.x. Could be 2.15+ by now. |
| **viem**                       | `2.23.x`  | MEDIUM     | Peer dep of wagmi v2. Fast-moving; use whatever wagmi's peer range requires. |
| **@rainbow-me/rainbowkit**     | `2.2.x`   | MEDIUM     | RainbowKit v2 tracks wagmi v2. Use latest 2.x. |
| **@tanstack/react-query**      | `5.62.x`  | MEDIUM     | Required peer dep of wagmi v2. Use latest 5.x. |
| **TypeScript**                 | `5.6.x`   | HIGH       | Match what Next.js 15 ships with.        |
| **Node.js**                    | `20 LTS` or `22 LTS` | HIGH | 20 LTS is safest; 22 LTS also works.   |

### Dev / Tooling

| Tool          | Notes                                                   |
| ------------- | ------------------------------------------------------- |
| **pnpm**      | Recommended package manager for monorepo (workspace support). npm also fine for a demo. |
| **Prettier + Solidity plugin** | `prettier-plugin-solidity` for consistent formatting. |
| **dotenv**    | For `.env` files holding RPC URLs and deployer private key (NEVER commit). |

---

## Configuration

### Solidity Compiler (foundry.toml)

```toml
[profile.default]
src = "contracts/src"
out = "contracts/out"
libs = ["contracts/lib"]
solc_version = "0.8.28"
optimizer = true
optimizer_runs = 200
evm_version = "shanghai"        # Base supports Shanghai opcodes (PUSH0)
via_ir = false                  # Not needed for simple contracts; speeds compilation

[profile.default.fmt]
line_length = 100
tab_width = 4

[rpc_endpoints]
base_mainnet = "${BASE_MAINNET_RPC_URL}"
base_sepolia = "${BASE_SEPOLIA_RPC_URL}"

[etherscan]
base_mainnet = { key = "${BASESCAN_API_KEY}", url = "https://api.basescan.org/api", chain = 8453 }
base_sepolia = { key = "${BASESCAN_API_KEY}", url = "https://api-sepolia.basescan.org/api", chain = 84532 }
```

### Remappings (remappings.txt)

```
@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/
forge-std/=lib/forge-std/src/
```

### wagmi config (frontend)

```ts
import { http, createConfig } from 'wagmi'
import { base } from 'wagmi/chains'
import { getDefaultConfig } from '@rainbow-me/rainbowkit'

export const config = getDefaultConfig({
  appName: 'ETH Payment Splitter',
  projectId: '<WALLETCONNECT_PROJECT_ID>',  // from cloud.walletconnect.com
  chains: [base],
  transports: {
    [base.id]: http('https://mainnet.base.org'),  // or Alchemy/Infura
  },
})
```

---

## Project Structure (Monorepo)

```
demo-ipe-ufsc/
  contracts/                  # Foundry project root
    foundry.toml
    remappings.txt
    src/
      PaymentSplitter.sol     # Main contract
    test/
      PaymentSplitter.t.sol   # Forge tests
    script/
      Deploy.s.sol            # Deployment script
    lib/
      forge-std/
      openzeppelin-contracts/
  frontend/                   # Next.js project root
    package.json
    next.config.ts
    app/
      layout.tsx
      page.tsx
      providers.tsx           # wagmi + RainbowKit + QueryClient
    lib/
      abi.ts                  # ABI exported from forge build artifacts
      contracts.ts            # Contract addresses per chain
    components/
      SplitConfig.tsx
      PaymentForm.tsx
    public/
  .env.example                # Template (no secrets)
  .gitignore
  README.md
```

**Key principle**: Keep `contracts/` and `frontend/` as independent subdirectories.
Each has its own toolchain. The only coupling is the ABI JSON (copy from
`contracts/out/` into `frontend/lib/abi.ts` after building).

---

## Deployment

### 1. Test locally

```bash
cd contracts
forge test -vvv
```

### 2. Deploy to Base Sepolia (testnet) first

```bash
forge script script/Deploy.s.sol:DeployScript \
  --rpc-url base_sepolia \
  --broadcast \
  --verify \
  -vvvv
```

### 3. Deploy to Base Mainnet

```bash
forge script script/Deploy.s.sol:DeployScript \
  --rpc-url base_mainnet \
  --broadcast \
  --verify \
  -vvvv
```

### Verification on BaseScan

- `--verify` flag in `forge script` auto-verifies using the `[etherscan]` config
  in `foundry.toml`.
- Get a free API key at https://basescan.org/myapikey.
- If auto-verify fails, manual fallback:

```bash
forge verify-contract <DEPLOYED_ADDRESS> src/PaymentSplitter.sol:PaymentSplitter \
  --chain 8453 \
  --etherscan-api-key $BASESCAN_API_KEY \
  --constructor-args $(cast abi-encode "constructor(address)" <OWNER_ADDRESS>)
```

### RPC Providers

| Provider     | Free tier | Notes                          |
| ------------ | --------- | ------------------------------ |
| Base public  | Yes       | `https://mainnet.base.org` -- rate-limited, fine for demo |
| Alchemy      | Yes       | Better for production; Base supported |
| Infura       | Yes       | Base supported                 |
| QuickNode    | Yes       | Base supported                 |

### Private Key Management

- For the live demo: use a **dedicated deployer wallet** with minimal funds.
- Store the private key in `.env` (never committed).
- For production: use `--ledger` or `--trezor` flags with forge script.

---

## Base-Specific Considerations

1. **EVM version**: Base (OP Stack / Bedrock) supports Shanghai EVM opcodes
   including `PUSH0`. Solidity 0.8.20+ defaults to Shanghai, so `PUSH0` works
   fine on Base. Set `evm_version = "shanghai"` explicitly for clarity.

2. **Gas costs**: Base L2 gas is cheap (~0.001-0.01 gwei for L2 execution) but
   there is an additional **L1 data fee** for calldata posted to Ethereum.
   For a payment splitter with short calldata, this is negligible but worth
   mentioning in the demo.

3. **No SELFDESTRUCT**: `SELFDESTRUCT` is deprecated post-Dencun. Do not use it.
   This is not Base-specific but applies everywhere.

4. **Block time**: Base produces blocks every 2 seconds. Confirmations are fast.
   Frontend can use shorter polling intervals than Ethereum mainnet.

5. **Finality**: Transactions are "soft finalized" quickly on L2 but true
   finality depends on L1 batch posting (~minutes). For a demo, soft finality
   is sufficient.

6. **No Cancun-specific opcodes needed**: The payment splitter does not need
   blob transactions or transient storage. Stick to well-established opcodes.

7. **Chain ID**: Base Mainnet = `8453`, Base Sepolia = `84532`. Ensure these
   are in your wagmi chain config.

---

## What NOT to Use

| Avoid                        | Reason                                                | Confidence |
| ---------------------------- | ----------------------------------------------------- | ---------- |
| **Hardhat**                  | Foundry is faster, native Solidity tests, better for demos. Hardhat adds JS complexity. | HIGH |
| **ethers.js**                | wagmi v2 uses viem natively. Mixing in ethers adds bundle size and confusion. | HIGH |
| **Truffle / Brownie**        | Deprecated / unmaintained.                            | HIGH |
| **OpenZeppelin v4.x**        | v5.x is current. v4 has different API patterns (e.g., `Ownable` constructor changed). | HIGH |
| **Solidity < 0.8.20**        | Misses `PUSH0` and other improvements. No reason to use older versions. | HIGH |
| **Solidity 0.9.x**           | Does not exist yet. Stick to 0.8.x.                  | HIGH |
| **Pages Router (Next.js)**   | App Router is the standard since Next.js 13.4+. Pages Router is legacy. | HIGH |
| **web3.js**                  | Legacy; viem is the modern replacement used by wagmi. | HIGH |
| **PaymentSplitter from OZ**  | OpenZeppelin had a `PaymentSplitter.sol` in v4 but it was removed in v5. The whole point of this demo is to build a custom, configurable one. | HIGH |
| **Upgradeable proxies**      | Overkill for an educational demo. Adds complexity without benefit here. | HIGH |
| **CREATE2 / factory pattern** | Not needed for a single deployment demo.             | MEDIUM |
| **Multicall / batching**     | Over-engineering for this use case.                   | MEDIUM |

---

## Summary of Confidence Levels

- **HIGH** = Well-established, unlikely to have changed since knowledge cutoff.
  Safe to use as-is.
- **MEDIUM** = Likely correct but fast-moving packages. Check for newer patch/minor
  versions before installing. The major version lines (wagmi v2, viem v2,
  RainbowKit v2, OZ v5) are very likely still current.
- Recommendation: Run `npm view <package> version` and check
  `github.com/OpenZeppelin/openzeppelin-contracts/releases` before pinning
  exact versions in `package.json` and `forge install` commands.
