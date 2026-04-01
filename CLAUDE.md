<!-- GSD:project-start source:PROJECT.md -->
## Project

**Demo IPE UFSC — Payment Splitter**

A configurable payment splitter dApp for a live demo at IPE UFSC. Users send ETH to a smart contract that automatically splits payments across multiple wallets based on owner-defined shares. Built on Base Mainnet with a Next.js frontend featuring RainbowKit wallet connection.

**Core Value:** ETH sent to the contract is correctly and transparently split to all configured recipients — every wei accounted for.

### Constraints

- **Network**: Base Mainnet — real money, real demo impact
- **Toolchain**: Foundry for contracts, Next.js + wagmi + RainbowKit for frontend
- **Security**: OpenZeppelin contracts for access control and reentrancy protection — this handles real ETH
- **Demo-ready**: Must be visually clear and work reliably in a live setting
<!-- GSD:project-end -->

<!-- GSD:stack-start source:research/STACK.md -->
## Technology Stack

## Overview
## Core Stack
| Layer        | Technology                | Role                                  |
| ------------ | ------------------------- | ------------------------------------- |
| Smart Contract | Solidity + Foundry       | Payment splitter logic, tests, deploy |
| Security     | OpenZeppelin Contracts    | Ownable, ReentrancyGuard              |
| Frontend     | Next.js (App Router)      | UI, server components                 |
| Wallet       | RainbowKit + wagmi + viem | Wallet connection, tx signing, reads  |
| Chain        | Base Mainnet              | L2 deployment target (OP Stack)       |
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
## Configuration
### Solidity Compiler (foundry.toml)
### Remappings (remappings.txt)
### wagmi config (frontend)
## Project Structure (Monorepo)
## Deployment
### 1. Test locally
### 2. Deploy to Base Sepolia (testnet) first
### 3. Deploy to Base Mainnet
### Verification on BaseScan
- `--verify` flag in `forge script` auto-verifies using the `[etherscan]` config
- Get a free API key at https://basescan.org/myapikey.
- If auto-verify fails, manual fallback:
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
## Base-Specific Considerations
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
## Summary of Confidence Levels
- **HIGH** = Well-established, unlikely to have changed since knowledge cutoff.
- **MEDIUM** = Likely correct but fast-moving packages. Check for newer patch/minor
- Recommendation: Run `npm view <package> version` and check
<!-- GSD:stack-end -->

<!-- GSD:conventions-start source:CONVENTIONS.md -->
## Conventions

Conventions not yet established. Will populate as patterns emerge during development.
<!-- GSD:conventions-end -->

<!-- GSD:architecture-start source:ARCHITECTURE.md -->
## Architecture

Architecture not yet mapped. Follow existing patterns found in the codebase.
<!-- GSD:architecture-end -->

<!-- GSD:workflow-start source:GSD defaults -->
## GSD Workflow Enforcement

Before using Edit, Write, or other file-changing tools, start work through a GSD command so planning artifacts and execution context stay in sync.

Use these entry points:
- `/gsd:quick` for small fixes, doc updates, and ad-hoc tasks
- `/gsd:debug` for investigation and bug fixing
- `/gsd:execute-phase` for planned phase work

Do not make direct repo edits outside a GSD workflow unless the user explicitly asks to bypass it.
<!-- GSD:workflow-end -->



<!-- GSD:profile-start -->
## Developer Profile

> Profile not yet configured. Run `/gsd:profile-user` to generate your developer profile.
> This section is managed by `generate-claude-profile` -- do not edit manually.
<!-- GSD:profile-end -->
