# Requirements: Demo IPE UFSC — Payment Splitter

**Defined:** 2026-04-01
**Core Value:** ETH sent to the contract is correctly and transparently split to all configured recipients — every wei accounted for.

## v1 Requirements

### Contract Core

- [ ] **CORE-01**: Owner can deposit ETH into the splitter contract
- [ ] **CORE-02**: Owner can set recipient addresses and their share percentages
- [ ] **CORE-03**: Owner can update recipient addresses and shares after initial setup
- [ ] **CORE-04**: Owner can trigger push distribution that sends ETH to all recipients based on their shares
- [ ] **CORE-05**: Contract correctly calculates each recipient's payout based on percentage shares
- [ ] **CORE-06**: Contract handles rounding dust (remainder goes to last recipient or stays in contract)

### Contract Security

- [ ] **SEC-01**: Only owner can configure recipients and trigger distributions (Ownable)
- [ ] **SEC-02**: Contract uses ReentrancyGuard on distribution function
- [ ] **SEC-03**: Contract emits events for deposits, share updates, and distributions
- [ ] **SEC-04**: Contract rejects distribution if no recipients are configured
- [ ] **SEC-05**: Share percentages must sum to 100% (or basis points to 10000)

### Contract Testing

- [ ] **TEST-01**: Foundry test suite covers deposit, configure, and distribute flows
- [ ] **TEST-02**: Tests verify correct ETH distribution amounts per recipient
- [ ] **TEST-03**: Tests verify edge cases (single recipient, max recipients, zero balance)
- [ ] **TEST-04**: Contract deployed and verified on Base Mainnet via forge script

### Frontend Wallet

- [ ] **WALL-01**: User can connect wallet via RainbowKit on Base Mainnet
- [ ] **WALL-02**: User can disconnect wallet
- [ ] **WALL-03**: App displays connected wallet address and ETH balance

### Frontend Owner Panel

- [ ] **OWN-01**: Owner can deposit ETH into the contract via the UI
- [ ] **OWN-02**: Owner can add/remove recipient addresses and set share percentages via the UI
- [ ] **OWN-03**: Owner can trigger distribution to all recipients via the UI
- [ ] **OWN-04**: UI validates that shares sum to 100% before submitting

### Frontend Display

- [ ] **DISP-01**: UI shows current recipient addresses and their share percentages
- [ ] **DISP-02**: UI shows contract ETH balance
- [ ] **DISP-03**: UI shows transaction status feedback (pending, confirmed, failed)

## v2 Requirements

### Enhanced Features

- **ENH-01**: Pull-based release() as alternative to push (recipients can withdraw)
- **ENH-02**: ERC-20 token support (USDC, DAI)
- **ENH-03**: Transaction history from contract events
- **ENH-04**: ENS/Basenames resolution for recipient addresses
- **ENH-05**: Shareable link to view a split configuration

## Out of Scope

| Feature | Reason |
|---------|--------|
| Factory pattern (multiple splits) | Single contract instance sufficient for demo |
| Upgradeable proxy | Unnecessary complexity for a demo |
| Multi-sig / role-based access | Single owner (Ownable) is sufficient |
| ERC-20 token splitting | ETH-only keeps demo focused |
| Mobile responsive | Desktop demo at university |
| DAO governance | Educational demo, not production DeFi |
| Auto-distribution on receive | Push model controlled by owner is clearer for demo |

## Traceability

| Requirement | Phase | Status |
|-------------|-------|--------|
| CORE-01 | Phase 1 — Contract Foundation | Pending |
| CORE-02 | Phase 1 — Contract Foundation | Pending |
| CORE-03 | Phase 1 — Contract Foundation | Pending |
| CORE-04 | Phase 1 — Contract Foundation | Pending |
| CORE-05 | Phase 1 — Contract Foundation | Pending |
| CORE-06 | Phase 1 — Contract Foundation | Pending |
| SEC-01  | Phase 1 — Contract Foundation | Pending |
| SEC-02  | Phase 1 — Contract Foundation | Pending |
| SEC-03  | Phase 1 — Contract Foundation | Pending |
| SEC-04  | Phase 1 — Contract Foundation | Pending |
| SEC-05  | Phase 1 — Contract Foundation | Pending |
| TEST-01 | Phase 1 — Contract Foundation | Pending |
| TEST-02 | Phase 1 — Contract Foundation | Pending |
| TEST-03 | Phase 1 — Contract Foundation | Pending |
| TEST-04 | Phase 1 — Contract Foundation | Pending |
| WALL-01 | Phase 2 — Frontend Shell | Pending |
| WALL-02 | Phase 2 — Frontend Shell | Pending |
| WALL-03 | Phase 2 — Frontend Shell | Pending |
| DISP-01 | Phase 2 — Frontend Shell | Pending |
| DISP-02 | Phase 2 — Frontend Shell | Pending |
| DISP-03 | Phase 2 — Frontend Shell | Pending |
| OWN-01  | Phase 3 — Owner Panel and Demo Polish | Pending |
| OWN-02  | Phase 3 — Owner Panel and Demo Polish | Pending |
| OWN-03  | Phase 3 — Owner Panel and Demo Polish | Pending |
| OWN-04  | Phase 3 — Owner Panel and Demo Polish | Pending |

**Coverage:**
- v1 requirements listed: 25 (file header stated 20; all listed requirements are mapped)
- Mapped to phases: 25
- Unmapped: 0

---
*Requirements defined: 2026-04-01*
*Last updated: 2026-04-01 after initial definition*
