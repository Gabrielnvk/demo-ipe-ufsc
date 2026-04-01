# Plan 1.1: Write PaymentSplitter.sol

Phase: 01 — Contract Foundation
Requirements: CORE-01, CORE-02, CORE-03, CORE-04, CORE-05, CORE-06, SEC-01, SEC-02, SEC-03, SEC-04, SEC-05
Depends on: Nothing (first plan)

---

## Objective

Initialize the Foundry project, install OpenZeppelin, and write a complete `PaymentSplitter.sol` contract that accepts ETH deposits, allows the owner to configure recipients with basis-point shares, and distributes ETH via a push model.

---

## Step 1: Initialize Foundry Project

Run these commands from the project root:

```bash
cd /Users/gabrielnovak/demo-ipe-ufsc
forge init contracts --no-commit
cd contracts
forge install OpenZeppelin/openzeppelin-contracts@v5.2.0 --no-commit
```

Remove boilerplate:

```bash
rm src/Counter.sol test/Counter.t.sol script/Counter.s.sol
```

## Step 2: Create remappings.txt

**File:** `/Users/gabrielnovak/demo-ipe-ufsc/contracts/remappings.txt`

```
@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/
forge-std/=lib/forge-std/src/
```

## Step 3: Create foundry.toml

**File:** `/Users/gabrielnovak/demo-ipe-ufsc/contracts/foundry.toml`

Replace the auto-generated `foundry.toml` with:

```toml
[profile.default]
src = "src"
out = "out"
libs = ["lib"]
solc_version = "0.8.28"
optimizer = true
optimizer_runs = 200
evm_version = "shanghai"
via_ir = false

[profile.default.fmt]
line_length = 100
tab_width = 4

[rpc_endpoints]
base_mainnet = "${BASE_MAINNET_RPC_URL}"

[etherscan]
base_mainnet = { key = "${BASESCAN_API_KEY}", url = "https://api.basescan.org/api", chain = 8453 }
```

## Step 4: Create .env.example

**File:** `/Users/gabrielnovak/demo-ipe-ufsc/contracts/.env.example`

```
PRIVATE_KEY=0xYOUR_PRIVATE_KEY_HERE
BASE_MAINNET_RPC_URL=https://mainnet.base.org
BASESCAN_API_KEY=YOUR_BASESCAN_API_KEY_HERE
```

## Step 5: Update .gitignore

**File:** `/Users/gabrielnovak/demo-ipe-ufsc/contracts/.gitignore`

Ensure these entries exist (forge init creates a basic one; add to it):

```
# Compiler output
cache/
out/

# Environment
.env

# Foundry broadcast logs
broadcast/

# OS
.DS_Store
```

## Step 6: Write PaymentSplitter.sol

**File:** `/Users/gabrielnovak/demo-ipe-ufsc/contracts/src/PaymentSplitter.sol`

### Full Contract Specification

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title PaymentSplitter
/// @notice Splits ETH payments among configured recipients based on basis-point shares.
/// @dev Owner configures payees and shares. Owner triggers push distribution.
///      Educational demo contract for IPE UFSC on Base Mainnet.
contract PaymentSplitter is Ownable, ReentrancyGuard {
    // -----------------------------------------------------------------------
    // Constants
    // -----------------------------------------------------------------------

    /// @notice Total basis points representing 100%.
    uint256 public constant TOTAL_SHARES = 10_000;

    /// @notice Maximum number of recipients allowed.
    uint256 public constant MAX_RECIPIENTS = 10;

    // -----------------------------------------------------------------------
    // State Variables
    // -----------------------------------------------------------------------

    /// @notice Ordered list of payee addresses.
    address[] private _payees;

    /// @notice Mapping from payee address to their share in basis points.
    mapping(address => uint256) private _shares;

    // -----------------------------------------------------------------------
    // Events
    // -----------------------------------------------------------------------

    /// @notice Emitted when ETH is received by the contract.
    /// @param from The sender address.
    /// @param amount The amount of ETH received in wei.
    event PaymentReceived(address indexed from, uint256 amount);

    /// @notice Emitted when payees and shares are updated.
    /// @param payees The new array of payee addresses.
    /// @param shares The new array of share values in basis points.
    event PayeesUpdated(address[] payees, uint256[] shares);

    /// @notice Emitted when ETH is distributed to all payees.
    /// @param totalAmount The total amount of ETH distributed in wei.
    /// @param recipientCount The number of recipients who received ETH.
    event PaymentDistributed(uint256 totalAmount, uint256 recipientCount);

    // -----------------------------------------------------------------------
    // Errors
    // -----------------------------------------------------------------------

    /// @notice Thrown when array lengths do not match.
    error LengthMismatch();

    /// @notice Thrown when the payees array is empty.
    error EmptyPayees();

    /// @notice Thrown when too many payees are provided.
    error TooManyPayees();

    /// @notice Thrown when a share value is zero.
    error ZeroShare();

    /// @notice Thrown when a payee address is the zero address.
    error ZeroAddress();

    /// @notice Thrown when a payee address is duplicated.
    error DuplicatePayee(address payee);

    /// @notice Thrown when shares do not sum to TOTAL_SHARES (10000).
    error SharesNotComplete(uint256 actual, uint256 expected);

    /// @notice Thrown when there is no ETH to distribute.
    error NoBalance();

    /// @notice Thrown when no payees are configured for distribution.
    error NoPayeesConfigured();

    /// @notice Thrown when an ETH transfer fails.
    error TransferFailed(address to, uint256 amount);

    // -----------------------------------------------------------------------
    // Constructor
    // -----------------------------------------------------------------------

    /// @notice Deploys the contract and sets the initial owner.
    /// @param initialOwner The address that will own the contract.
    constructor(address initialOwner) Ownable(initialOwner) {}

    // -----------------------------------------------------------------------
    // Receive
    // -----------------------------------------------------------------------

    /// @notice Accepts ETH deposits. Anyone can send ETH to this contract.
    receive() external payable {
        emit PaymentReceived(msg.sender, msg.value);
    }

    // -----------------------------------------------------------------------
    // Owner Functions
    // -----------------------------------------------------------------------

    /// @notice Sets (or replaces) the list of payees and their shares.
    /// @dev Shares must sum to exactly 10000 (basis points).
    ///      Clears any previous configuration before setting the new one.
    ///      Reverts if arrays are empty, mismatched, or contain invalid values.
    /// @param payees_ Array of recipient addresses.
    /// @param shares_ Array of share values in basis points, parallel to payees_.
    function setPayees(
        address[] calldata payees_,
        uint256[] calldata shares_
    ) external onlyOwner {
        // --- Checks ---
        if (payees_.length != shares_.length) revert LengthMismatch();
        if (payees_.length == 0) revert EmptyPayees();
        if (payees_.length > MAX_RECIPIENTS) revert TooManyPayees();

        // Clear previous payees' shares from mapping
        for (uint256 i = 0; i < _payees.length; i++) {
            delete _shares[_payees[i]];
        }
        // Clear the array
        delete _payees;

        // Validate and store new configuration
        uint256 totalShares = 0;
        for (uint256 i = 0; i < payees_.length; i++) {
            if (payees_[i] == address(0)) revert ZeroAddress();
            if (shares_[i] == 0) revert ZeroShare();
            if (_shares[payees_[i]] != 0) revert DuplicatePayee(payees_[i]);

            _payees.push(payees_[i]);
            _shares[payees_[i]] = shares_[i];
            totalShares += shares_[i];
        }

        if (totalShares != TOTAL_SHARES) {
            revert SharesNotComplete(totalShares, TOTAL_SHARES);
        }

        emit PayeesUpdated(payees_, shares_);
    }

    /// @notice Distributes the entire contract balance to all configured payees.
    /// @dev Uses push pattern: iterates through payees and sends ETH via call.
    ///      The last recipient receives the remainder to handle rounding dust.
    ///      Reverts if no payees configured or no ETH balance.
    function distribute() external onlyOwner nonReentrant {
        uint256 balance = address(this).balance;
        if (balance == 0) revert NoBalance();
        if (_payees.length == 0) revert NoPayeesConfigured();

        uint256 distributed = 0;
        uint256 count = _payees.length;

        for (uint256 i = 0; i < count; i++) {
            uint256 amount;

            if (i == count - 1) {
                // Last recipient gets the remainder (dust handling - CORE-06)
                amount = balance - distributed;
            } else {
                amount = (balance * _shares[_payees[i]]) / TOTAL_SHARES;
            }

            distributed += amount;

            (bool success, ) = _payees[i].call{value: amount}("");
            if (!success) revert TransferFailed(_payees[i], amount);
        }

        emit PaymentDistributed(balance, count);
    }

    // -----------------------------------------------------------------------
    // View Functions
    // -----------------------------------------------------------------------

    /// @notice Returns the list of all configured payee addresses.
    /// @return Array of payee addresses.
    function getPayees() external view returns (address[] memory) {
        return _payees;
    }

    /// @notice Returns the share (in basis points) for a given payee.
    /// @param payee The address to query.
    /// @return The share in basis points (0 if not a payee).
    function getShares(address payee) external view returns (uint256) {
        return _shares[payee];
    }

    /// @notice Returns the current ETH balance held by the contract.
    /// @return The balance in wei.
    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
```

### Contract specification summary

| Element | Detail |
|---------|--------|
| **Inherits** | `Ownable` (OZ v5), `ReentrancyGuard` (OZ v5) |
| **Constants** | `TOTAL_SHARES = 10000`, `MAX_RECIPIENTS = 10` |
| **State** | `address[] _payees`, `mapping(address => uint256) _shares` |
| **Constructor** | `constructor(address initialOwner)` -- sets owner via OZ Ownable |
| **receive()** | Accepts ETH, emits `PaymentReceived` (CORE-01, SEC-03) |
| **setPayees()** | `onlyOwner`, validates lengths/sums/zero-addr/duplicates, replaces full config (CORE-02, CORE-03, SEC-01, SEC-05) |
| **distribute()** | `onlyOwner nonReentrant`, pushes ETH to all payees, last gets remainder (CORE-04, CORE-05, CORE-06, SEC-01, SEC-02, SEC-04) |
| **getPayees()** | Returns full payee array |
| **getShares(address)** | Returns bps for one address |
| **getBalance()** | Returns `address(this).balance` |
| **Events** | `PaymentReceived`, `PayeesUpdated`, `PaymentDistributed` (SEC-03) |
| **Custom errors** | Gas-efficient revert messages for all failure cases |

### Requirement coverage

| Requirement | How it is met |
|-------------|---------------|
| CORE-01 | `receive() external payable` accepts ETH from anyone |
| CORE-02 | `setPayees()` sets recipients and shares |
| CORE-03 | `setPayees()` clears old config and replaces it -- can be called multiple times |
| CORE-04 | `distribute()` pushes ETH to all payees in one tx |
| CORE-05 | `(balance * shares[payee]) / TOTAL_SHARES` computes correct payout |
| CORE-06 | Last recipient gets `balance - distributed` (remainder/dust) |
| SEC-01 | `onlyOwner` on `setPayees()` and `distribute()` |
| SEC-02 | `nonReentrant` on `distribute()` |
| SEC-03 | Three events: `PaymentReceived`, `PayeesUpdated`, `PaymentDistributed` |
| SEC-04 | `distribute()` reverts with `NoPayeesConfigured` if `_payees.length == 0` |
| SEC-05 | `setPayees()` requires `totalShares == 10000` |

## Step 7: Verify Compilation

```bash
cd /Users/gabrielnovak/demo-ipe-ufsc/contracts
forge build
```

Expected output: successful compilation with no errors or warnings.

---

## Acceptance Criteria

1. `forge build` compiles with zero errors.
2. `contracts/src/PaymentSplitter.sol` exists and contains all functions listed above.
3. `contracts/remappings.txt` exists with correct OZ mapping.
4. `contracts/foundry.toml` is configured for Solidity 0.8.28, Shanghai EVM, Base Mainnet RPC and Basescan verification.
5. No boilerplate Counter files remain.

---

*Plan created: 2026-04-01*
