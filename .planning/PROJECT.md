# Demo IPE UFSC — Payment Splitter

## What This Is

A configurable payment splitter dApp for a live demo at IPE UFSC. Users send ETH to a smart contract that automatically splits payments across multiple wallets based on owner-defined shares. Built on Base Mainnet with a Next.js frontend featuring RainbowKit wallet connection.

## Core Value

ETH sent to the contract is correctly and transparently split to all configured recipients — every wei accounted for.

## Requirements

### Validated

(None yet — ship to validate)

### Active

- [ ] Smart contract that receives ETH and splits it across configurable recipients
- [ ] Owner can add, remove, and update recipient wallets and their share percentages
- [ ] Shares are enforced on-chain — no trust required
- [ ] Next.js frontend with RainbowKit wallet connection on Base Mainnet
- [ ] UI to send ETH to the splitter contract
- [ ] UI to view current recipients and their share percentages
- [ ] Owner-only UI to configure recipients and shares
- [ ] Transaction feedback — pending, confirmed, failed states
- [ ] Withdraw/release pattern for recipients to claim their share

### Out of Scope

- ERC-20 token splitting — ETH only for demo simplicity
- Multi-sig or role-based access — single owner (Ownable) is sufficient for demo
- Factory pattern (anyone creating splits) — single contract instance for demo
- Gas optimization beyond basics — demo product, not production DeFi
- Mobile-responsive design — desktop demo at university

## Context

- **Audience**: University students at IPE UFSC seeing smart contracts for the first time
- **Purpose**: Educational demo showing how on-chain payment logic works in practice
- **Gabriel's background**: DeFi developer experienced with Uniswap v4 Hooks, Base, Foundry
- **Prior work**: DCA-Uniswap-Hooks project on Base (similar stack familiarity)
- **OpenZeppelin**: Will use OZ contracts for Ownable and security patterns

## Constraints

- **Network**: Base Mainnet — real money, real demo impact
- **Toolchain**: Foundry for contracts, Next.js + wagmi + RainbowKit for frontend
- **Security**: OpenZeppelin contracts for access control and reentrancy protection — this handles real ETH
- **Demo-ready**: Must be visually clear and work reliably in a live setting

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Base Mainnet over testnet | Real transactions make the demo more impactful for students | — Pending |
| Foundry over Hardhat | Gabriel's preferred toolchain, faster compilation | — Pending |
| Configurable splits over fixed | Shows the power of on-chain state management in the demo | — Pending |
| ETH-only | Keeps the contract simple and the demo focused | — Pending |
| Pull pattern (withdraw) over push | Safer — avoids reentrancy and failed transfer issues | — Pending |

## Evolution

This document evolves at phase transitions and milestone boundaries.

**After each phase transition** (via `/gsd:transition`):
1. Requirements invalidated? -> Move to Out of Scope with reason
2. Requirements validated? -> Move to Validated with phase reference
3. New requirements emerged? -> Add to Active
4. Decisions to log? -> Add to Key Decisions
5. "What This Is" still accurate? -> Update if drifted

**After each milestone** (via `/gsd:complete-milestone`):
1. Full review of all sections
2. Core Value check — still the right priority?
3. Audit Out of Scope — reasons still valid?
4. Update Context with current state

---
*Last updated: 2026-04-01 after initialization*
