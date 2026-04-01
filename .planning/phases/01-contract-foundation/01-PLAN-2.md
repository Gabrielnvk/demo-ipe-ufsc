# Plan 1.2: Test Suite + Deploy

Phase: 01 — Contract Foundation
Requirements: TEST-01, TEST-02, TEST-03, TEST-04
Depends on: Plan 1.1 (PaymentSplitter.sol must exist and compile)

---

## Objective

Write a comprehensive Foundry test suite covering all deposit, configure, distribute, and edge-case scenarios, then write the deployment script and deploy + verify on Base Mainnet.

---

## Step 1: Write PaymentSplitter.t.sol

**File:** `/Users/gabrielnovak/demo-ipe-ufsc/contracts/test/PaymentSplitter.t.sol`

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test, console} from "forge-std/Test.sol";
import {PaymentSplitter} from "../src/PaymentSplitter.sol";

contract PaymentSplitterTest is Test {
    PaymentSplitter public splitter;

    address public owner;
    address public alice;
    address public bob;
    address public charlie;
    address public nonOwner;

    // -----------------------------------------------------------------------
    // Setup
    // -----------------------------------------------------------------------

    function setUp() public {
        owner = makeAddr("owner");
        alice = makeAddr("alice");
        bob = makeAddr("bob");
        charlie = makeAddr("charlie");
        nonOwner = makeAddr("nonOwner");

        vm.prank(owner);
        splitter = new PaymentSplitter(owner);
    }

    // -----------------------------------------------------------------------
    // Helpers
    // -----------------------------------------------------------------------

    /// @dev Configure 3 payees with 50/30/20 split and fund the contract.
    function _configureThreePayees() internal {
        address[] memory payees = new address[](3);
        uint256[] memory shares = new uint256[](3);
        payees[0] = alice;
        payees[1] = bob;
        payees[2] = charlie;
        shares[0] = 5000; // 50%
        shares[1] = 3000; // 30%
        shares[2] = 2000; // 20%

        vm.prank(owner);
        splitter.setPayees(payees, shares);
    }

    /// @dev Send ETH to the splitter contract.
    function _deposit(uint256 amount) internal {
        vm.deal(owner, amount);
        vm.prank(owner);
        (bool success, ) = address(splitter).call{value: amount}("");
        assertTrue(success, "Deposit failed");
    }

    // -----------------------------------------------------------------------
    // TEST: Deposit (TEST-01)
    // -----------------------------------------------------------------------

    /// @notice Owner sends ETH, contract balance increases. (CORE-01)
    function test_Deposit() public {
        _deposit(1 ether);
        assertEq(splitter.getBalance(), 1 ether);
    }

    /// @notice Multiple deposits accumulate correctly.
    function test_MultipleDeposits() public {
        _deposit(1 ether);
        _deposit(0.5 ether);
        assertEq(splitter.getBalance(), 1.5 ether);
    }

    /// @notice PaymentReceived event is emitted on deposit. (SEC-03)
    function test_DepositEmitsEvent() public {
        vm.deal(owner, 1 ether);
        vm.prank(owner);
        vm.expectEmit(true, false, false, true);
        emit PaymentSplitter.PaymentReceived(owner, 1 ether);
        (bool success, ) = address(splitter).call{value: 1 ether}("");
        assertTrue(success);
    }

    /// @notice Non-owner can also deposit ETH. (CORE-01 — anyone can send)
    function test_NonOwnerCanDeposit() public {
        vm.deal(nonOwner, 1 ether);
        vm.prank(nonOwner);
        (bool success, ) = address(splitter).call{value: 1 ether}("");
        assertTrue(success);
        assertEq(splitter.getBalance(), 1 ether);
    }

    // -----------------------------------------------------------------------
    // TEST: Set Payees (TEST-01)
    // -----------------------------------------------------------------------

    /// @notice Owner can set payees and shares. (CORE-02)
    function test_SetPayees() public {
        address[] memory payees = new address[](2);
        uint256[] memory shares = new uint256[](2);
        payees[0] = alice;
        payees[1] = bob;
        shares[0] = 6000;
        shares[1] = 4000;

        vm.prank(owner);
        splitter.setPayees(payees, shares);

        address[] memory storedPayees = splitter.getPayees();
        assertEq(storedPayees.length, 2);
        assertEq(storedPayees[0], alice);
        assertEq(storedPayees[1], bob);
        assertEq(splitter.getShares(alice), 6000);
        assertEq(splitter.getShares(bob), 4000);
    }

    /// @notice PayeesUpdated event is emitted. (SEC-03)
    function test_SetPayeesEmitsEvent() public {
        address[] memory payees = new address[](1);
        uint256[] memory shares = new uint256[](1);
        payees[0] = alice;
        shares[0] = 10000;

        vm.prank(owner);
        vm.expectEmit(false, false, false, true);
        emit PaymentSplitter.PayeesUpdated(payees, shares);
        splitter.setPayees(payees, shares);
    }

    // -----------------------------------------------------------------------
    // TEST: Update Payees (TEST-01)
    // -----------------------------------------------------------------------

    /// @notice Owner can update existing payee configuration. (CORE-03)
    function test_UpdatePayees() public {
        // Initial config
        _configureThreePayees();
        assertEq(splitter.getShares(alice), 5000);

        // Update to 2 payees
        address[] memory payees = new address[](2);
        uint256[] memory shares = new uint256[](2);
        payees[0] = alice;
        payees[1] = bob;
        shares[0] = 7000;
        shares[1] = 3000;

        vm.prank(owner);
        splitter.setPayees(payees, shares);

        address[] memory storedPayees = splitter.getPayees();
        assertEq(storedPayees.length, 2);
        assertEq(splitter.getShares(alice), 7000);
        assertEq(splitter.getShares(bob), 3000);
        // Charlie's share should be cleared
        assertEq(splitter.getShares(charlie), 0);
    }

    // -----------------------------------------------------------------------
    // TEST: Distribute (TEST-01, TEST-02)
    // -----------------------------------------------------------------------

    /// @notice Distribute splits ETH correctly among 3 payees. (CORE-04, CORE-05)
    function test_Distribute() public {
        _configureThreePayees(); // 50/30/20
        _deposit(1 ether);

        uint256 aliceBefore = alice.balance;
        uint256 bobBefore = bob.balance;
        uint256 charlieBefore = charlie.balance;

        vm.prank(owner);
        splitter.distribute();

        assertEq(alice.balance - aliceBefore, 0.5 ether);   // 50%
        assertEq(bob.balance - bobBefore, 0.3 ether);       // 30%
        assertEq(charlie.balance - charlieBefore, 0.2 ether); // 20%
        assertEq(splitter.getBalance(), 0);
    }

    /// @notice PaymentDistributed event is emitted. (SEC-03)
    function test_DistributeEmitsEvent() public {
        _configureThreePayees();
        _deposit(1 ether);

        vm.prank(owner);
        vm.expectEmit(false, false, false, true);
        emit PaymentSplitter.PaymentDistributed(1 ether, 3);
        splitter.distribute();
    }

    // -----------------------------------------------------------------------
    // TEST: Distribute Rounding / Dust (TEST-02, TEST-03)
    // -----------------------------------------------------------------------

    /// @notice Rounding dust goes to last recipient. (CORE-06)
    function test_DistributeRounding() public {
        // 3333 + 3333 + 3334 = 10000
        address[] memory payees = new address[](3);
        uint256[] memory shares = new uint256[](3);
        payees[0] = alice;
        payees[1] = bob;
        payees[2] = charlie;
        shares[0] = 3333;
        shares[1] = 3333;
        shares[2] = 3334;

        vm.prank(owner);
        splitter.setPayees(payees, shares);

        // Use an amount that causes rounding: 1 ether
        _deposit(1 ether);

        vm.prank(owner);
        splitter.distribute();

        uint256 aliceGot = alice.balance;
        uint256 bobGot = bob.balance;
        uint256 charlieGot = charlie.balance;

        // Alice and Bob each get floor(1e18 * 3333 / 10000) = 333300000000000000
        assertEq(aliceGot, 333300000000000000);
        assertEq(bobGot, 333300000000000000);
        // Charlie gets remainder: 1e18 - 333300000000000000 - 333300000000000000 = 333400000000000000
        assertEq(charlieGot, 333400000000000000);

        // Total distributed equals deposit exactly
        assertEq(aliceGot + bobGot + charlieGot, 1 ether);
        // Contract is empty
        assertEq(splitter.getBalance(), 0);
    }

    /// @notice Rounding with a very small deposit (1 wei). (TEST-03 edge case)
    function test_DistributeOneWei() public {
        _configureThreePayees(); // 50/30/20
        _deposit(1);

        vm.prank(owner);
        splitter.distribute();

        // floor(1 * 5000 / 10000) = 0
        // floor(1 * 3000 / 10000) = 0
        // remainder = 1 - 0 - 0 = 1 (last recipient gets it)
        assertEq(alice.balance, 0);
        assertEq(bob.balance, 0);
        assertEq(charlie.balance, 1);
        assertEq(splitter.getBalance(), 0);
    }

    // -----------------------------------------------------------------------
    // TEST: Only Owner Can Set Payees (TEST-03)
    // -----------------------------------------------------------------------

    /// @notice Non-owner cannot call setPayees. (SEC-01)
    function test_OnlyOwnerCanSetPayees() public {
        address[] memory payees = new address[](1);
        uint256[] memory shares = new uint256[](1);
        payees[0] = alice;
        shares[0] = 10000;

        vm.prank(nonOwner);
        vm.expectRevert(
            abi.encodeWithSignature(
                "OwnableUnauthorizedAccount(address)",
                nonOwner
            )
        );
        splitter.setPayees(payees, shares);
    }

    // -----------------------------------------------------------------------
    // TEST: Only Owner Can Distribute (TEST-03)
    // -----------------------------------------------------------------------

    /// @notice Non-owner cannot call distribute. (SEC-01)
    function test_OnlyOwnerCanDistribute() public {
        _configureThreePayees();
        _deposit(1 ether);

        vm.prank(nonOwner);
        vm.expectRevert(
            abi.encodeWithSignature(
                "OwnableUnauthorizedAccount(address)",
                nonOwner
            )
        );
        splitter.distribute();
    }

    // -----------------------------------------------------------------------
    // TEST: Distribute With No Payees (TEST-03)
    // -----------------------------------------------------------------------

    /// @notice Distribution reverts when no payees are configured. (SEC-04)
    function test_DistributeNoPayees() public {
        _deposit(1 ether);

        vm.prank(owner);
        vm.expectRevert(PaymentSplitter.NoPayeesConfigured.selector);
        splitter.distribute();
    }

    // -----------------------------------------------------------------------
    // TEST: Shares Must Sum to 10000 (TEST-03)
    // -----------------------------------------------------------------------

    /// @notice Shares that do not sum to 10000 revert. (SEC-05)
    function test_SharesMustSumTo10000() public {
        address[] memory payees = new address[](2);
        uint256[] memory shares = new uint256[](2);
        payees[0] = alice;
        payees[1] = bob;
        shares[0] = 5000;
        shares[1] = 3000; // sum = 8000, not 10000

        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                PaymentSplitter.SharesNotComplete.selector,
                8000,
                10000
            )
        );
        splitter.setPayees(payees, shares);
    }

    /// @notice Shares that exceed 10000 also revert.
    function test_SharesExceed10000() public {
        address[] memory payees = new address[](2);
        uint256[] memory shares = new uint256[](2);
        payees[0] = alice;
        payees[1] = bob;
        shares[0] = 6000;
        shares[1] = 5000; // sum = 11000

        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                PaymentSplitter.SharesNotComplete.selector,
                11000,
                10000
            )
        );
        splitter.setPayees(payees, shares);
    }

    // -----------------------------------------------------------------------
    // TEST: Single Recipient (TEST-03)
    // -----------------------------------------------------------------------

    /// @notice A single recipient receives 100% of the balance.
    function test_SingleRecipient() public {
        address[] memory payees = new address[](1);
        uint256[] memory shares = new uint256[](1);
        payees[0] = alice;
        shares[0] = 10000; // 100%

        vm.prank(owner);
        splitter.setPayees(payees, shares);

        _deposit(2.5 ether);

        vm.prank(owner);
        splitter.distribute();

        assertEq(alice.balance, 2.5 ether);
        assertEq(splitter.getBalance(), 0);
    }

    // -----------------------------------------------------------------------
    // TEST: Max Recipients (TEST-03)
    // -----------------------------------------------------------------------

    /// @notice 10 recipients (max) all receive correct amounts.
    function test_MaxRecipients() public {
        address[] memory payees = new address[](10);
        uint256[] memory shares = new uint256[](10);

        // Each gets 1000 bps (10%)
        for (uint256 i = 0; i < 10; i++) {
            payees[i] = makeAddr(string(abi.encodePacked("recipient", i)));
            shares[i] = 1000;
        }

        vm.prank(owner);
        splitter.setPayees(payees, shares);

        _deposit(10 ether);

        vm.prank(owner);
        splitter.distribute();

        // Each recipient should get exactly 1 ether (10% of 10 ETH)
        for (uint256 i = 0; i < 9; i++) {
            assertEq(payees[i].balance, 1 ether);
        }
        // Last recipient gets remainder which should also be 1 ether
        assertEq(payees[9].balance, 1 ether);

        assertEq(splitter.getBalance(), 0);
    }

    // -----------------------------------------------------------------------
    // TEST: Additional Edge Cases (TEST-03)
    // -----------------------------------------------------------------------

    /// @notice Distribute with zero balance reverts.
    function test_DistributeZeroBalance() public {
        _configureThreePayees();

        vm.prank(owner);
        vm.expectRevert(PaymentSplitter.NoBalance.selector);
        splitter.distribute();
    }

    /// @notice Cannot set payees with mismatched array lengths.
    function test_SetPayeesLengthMismatch() public {
        address[] memory payees = new address[](2);
        uint256[] memory shares = new uint256[](1);
        payees[0] = alice;
        payees[1] = bob;
        shares[0] = 10000;

        vm.prank(owner);
        vm.expectRevert(PaymentSplitter.LengthMismatch.selector);
        splitter.setPayees(payees, shares);
    }

    /// @notice Cannot set payees with empty arrays.
    function test_SetPayeesEmpty() public {
        address[] memory payees = new address[](0);
        uint256[] memory shares = new uint256[](0);

        vm.prank(owner);
        vm.expectRevert(PaymentSplitter.EmptyPayees.selector);
        splitter.setPayees(payees, shares);
    }

    /// @notice Cannot exceed MAX_RECIPIENTS (10).
    function test_SetPayeesTooMany() public {
        address[] memory payees = new address[](11);
        uint256[] memory shares = new uint256[](11);
        for (uint256 i = 0; i < 11; i++) {
            payees[i] = makeAddr(string(abi.encodePacked("toomany", i)));
            shares[i] = 909;
        }
        // Fix last to make sum = 10000: 909 * 10 = 9090, last = 910
        shares[10] = 910;

        vm.prank(owner);
        vm.expectRevert(PaymentSplitter.TooManyPayees.selector);
        splitter.setPayees(payees, shares);
    }

    /// @notice Cannot include zero address as a payee.
    function test_SetPayeesZeroAddress() public {
        address[] memory payees = new address[](1);
        uint256[] memory shares = new uint256[](1);
        payees[0] = address(0);
        shares[0] = 10000;

        vm.prank(owner);
        vm.expectRevert(PaymentSplitter.ZeroAddress.selector);
        splitter.setPayees(payees, shares);
    }

    /// @notice Cannot include a share of zero.
    function test_SetPayeesZeroShare() public {
        address[] memory payees = new address[](2);
        uint256[] memory shares = new uint256[](2);
        payees[0] = alice;
        payees[1] = bob;
        shares[0] = 10000;
        shares[1] = 0;

        vm.prank(owner);
        vm.expectRevert(PaymentSplitter.ZeroShare.selector);
        splitter.setPayees(payees, shares);
    }

    /// @notice Cannot include duplicate payee addresses.
    function test_SetPayeesDuplicate() public {
        address[] memory payees = new address[](2);
        uint256[] memory shares = new uint256[](2);
        payees[0] = alice;
        payees[1] = alice; // duplicate
        shares[0] = 5000;
        shares[1] = 5000;

        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(PaymentSplitter.DuplicatePayee.selector, alice)
        );
        splitter.setPayees(payees, shares);
    }

    /// @notice Distribute twice: second time reverts with NoBalance.
    function test_DistributeTwice() public {
        _configureThreePayees();
        _deposit(1 ether);

        vm.prank(owner);
        splitter.distribute();
        assertEq(splitter.getBalance(), 0);

        vm.prank(owner);
        vm.expectRevert(PaymentSplitter.NoBalance.selector);
        splitter.distribute();
    }

    /// @notice Verify getPayees returns empty array initially.
    function test_GetPayeesInitiallyEmpty() public view {
        address[] memory payees = splitter.getPayees();
        assertEq(payees.length, 0);
    }

    /// @notice Verify getShares returns 0 for non-payee.
    function test_GetSharesNonPayee() public view {
        assertEq(splitter.getShares(alice), 0);
    }

    /// @notice Owner is set correctly.
    function test_OwnerIsSet() public view {
        assertEq(splitter.owner(), owner);
    }

    /// @notice TOTAL_SHARES constant is 10000.
    function test_TotalSharesConstant() public view {
        assertEq(splitter.TOTAL_SHARES(), 10000);
    }
}
```

### Test coverage summary

| Test Name | Requirement(s) | What It Verifies |
|-----------|----------------|------------------|
| `test_Deposit` | CORE-01, TEST-01 | ETH deposit increases balance |
| `test_MultipleDeposits` | CORE-01 | Multiple deposits accumulate |
| `test_DepositEmitsEvent` | SEC-03 | PaymentReceived event emitted |
| `test_NonOwnerCanDeposit` | CORE-01 | Anyone can send ETH |
| `test_SetPayees` | CORE-02, TEST-01 | Payees and shares stored correctly |
| `test_SetPayeesEmitsEvent` | SEC-03 | PayeesUpdated event emitted |
| `test_UpdatePayees` | CORE-03, TEST-01 | Config can be replaced; old shares cleared |
| `test_Distribute` | CORE-04, CORE-05, TEST-01, TEST-02 | Correct split amounts for 50/30/20 |
| `test_DistributeEmitsEvent` | SEC-03 | PaymentDistributed event emitted |
| `test_DistributeRounding` | CORE-06, TEST-02 | Dust goes to last recipient; total = deposit |
| `test_DistributeOneWei` | CORE-06, TEST-03 | Edge case: 1 wei distributed correctly |
| `test_OnlyOwnerCanSetPayees` | SEC-01, TEST-03 | Non-owner reverts with OwnableUnauthorizedAccount |
| `test_OnlyOwnerCanDistribute` | SEC-01, TEST-03 | Non-owner reverts with OwnableUnauthorizedAccount |
| `test_DistributeNoPayees` | SEC-04, TEST-03 | Reverts when no payees configured |
| `test_SharesMustSumTo10000` | SEC-05, TEST-03 | Shares < 10000 revert |
| `test_SharesExceed10000` | SEC-05, TEST-03 | Shares > 10000 revert |
| `test_SingleRecipient` | TEST-03 | 100% to one address works |
| `test_MaxRecipients` | TEST-03 | 10 recipients all get correct amounts |
| `test_DistributeZeroBalance` | TEST-03 | Zero balance reverts |
| `test_SetPayeesLengthMismatch` | TEST-03 | Mismatched arrays revert |
| `test_SetPayeesEmpty` | TEST-03 | Empty arrays revert |
| `test_SetPayeesTooMany` | TEST-03 | >10 payees revert |
| `test_SetPayeesZeroAddress` | TEST-03 | Zero address reverts |
| `test_SetPayeesZeroShare` | TEST-03 | Zero share reverts |
| `test_SetPayeesDuplicate` | TEST-03 | Duplicate payee reverts |
| `test_DistributeTwice` | TEST-03 | Second distribute reverts (no balance) |
| `test_GetPayeesInitiallyEmpty` | TEST-01 | Initial state is empty |
| `test_GetSharesNonPayee` | TEST-01 | Non-payee returns 0 shares |
| `test_OwnerIsSet` | SEC-01 | Owner set in constructor |
| `test_TotalSharesConstant` | SEC-05 | Constant equals 10000 |

---

## Step 2: Run Tests

```bash
cd /Users/gabrielnovak/demo-ipe-ufsc/contracts
forge test -vvv
```

All 30 tests must pass. Expected output ends with `ok (30 tests)` or similar.

---

## Step 3: Write Deploy.s.sol

**File:** `/Users/gabrielnovak/demo-ipe-ufsc/contracts/script/Deploy.s.sol`

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Script, console} from "forge-std/Script.sol";
import {PaymentSplitter} from "../src/PaymentSplitter.sol";

contract DeployScript is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console.log("Deploying PaymentSplitter...");
        console.log("Deployer address:", deployer);
        console.log("Deployer balance:", deployer.balance);

        vm.startBroadcast(deployerPrivateKey);

        PaymentSplitter splitter = new PaymentSplitter(deployer);

        vm.stopBroadcast();

        console.log("PaymentSplitter deployed at:", address(splitter));
        console.log("Owner:", splitter.owner());
    }
}
```

---

## Step 4: Prepare Environment for Deployment

### 4a. Create .env file (do NOT commit)

```bash
cd /Users/gabrielnovak/demo-ipe-ufsc/contracts
cp .env.example .env
# Edit .env with real values:
#   PRIVATE_KEY=0x<your_deployer_private_key>
#   BASE_MAINNET_RPC_URL=https://mainnet.base.org
#   BASESCAN_API_KEY=<your_basescan_api_key>
```

### 4b. Fund the deployer wallet

The deployer wallet needs a small amount of ETH on Base for gas. Approximately 0.001 ETH should be sufficient. Send ETH to the deployer address on Base Mainnet.

### 4c. Load environment variables

```bash
source .env
```

---

## Step 5: Deploy to Base Mainnet

### 5a. Dry run (no broadcast)

```bash
cd /Users/gabrielnovak/demo-ipe-ufsc/contracts

forge script script/Deploy.s.sol:DeployScript \
  --rpc-url base_mainnet \
  -vvvv
```

Verify the output shows correct deployer address and no errors.

### 5b. Actual deployment with verification

```bash
forge script script/Deploy.s.sol:DeployScript \
  --rpc-url base_mainnet \
  --broadcast \
  --verify \
  -vvvv
```

Record the deployed contract address from the console output.

---

## Step 6: Verify on BaseScan (fallback)

If `--verify` in the deploy script did not auto-verify, run manually:

```bash
forge verify-contract <DEPLOYED_ADDRESS> \
  src/PaymentSplitter.sol:PaymentSplitter \
  --chain 8453 \
  --etherscan-api-key $BASESCAN_API_KEY \
  --constructor-args $(cast abi-encode "constructor(address)" <DEPLOYER_ADDRESS>)
```

---

## Step 7: Post-Deployment Validation

Run a manual round-trip test on Base Mainnet using `cast`:

### 7a. Configure 3 test recipients

```bash
# Encode the setPayees call with 3 addresses and shares (50/30/20)
cast send <CONTRACT_ADDRESS> \
  "setPayees(address[],uint256[])" \
  "[<ALICE_ADDRESS>,<BOB_ADDRESS>,<CHARLIE_ADDRESS>]" \
  "[5000,3000,2000]" \
  --rpc-url $BASE_MAINNET_RPC_URL \
  --private-key $PRIVATE_KEY
```

### 7b. Deposit ETH

```bash
cast send <CONTRACT_ADDRESS> \
  --value 0.003ether \
  --rpc-url $BASE_MAINNET_RPC_URL \
  --private-key $PRIVATE_KEY
```

### 7c. Verify state via view calls

```bash
# Check balance
cast call <CONTRACT_ADDRESS> "getBalance()" --rpc-url $BASE_MAINNET_RPC_URL

# Check payees
cast call <CONTRACT_ADDRESS> "getPayees()" --rpc-url $BASE_MAINNET_RPC_URL

# Check shares
cast call <CONTRACT_ADDRESS> "getShares(address)" <ALICE_ADDRESS> --rpc-url $BASE_MAINNET_RPC_URL
```

### 7d. Distribute

```bash
cast send <CONTRACT_ADDRESS> \
  "distribute()" \
  --rpc-url $BASE_MAINNET_RPC_URL \
  --private-key $PRIVATE_KEY
```

### 7e. Verify on BaseScan

Open `https://basescan.org/address/<CONTRACT_ADDRESS>` and confirm:
1. Source code is verified (green checkmark)
2. Internal transactions show the correct ETH splits to each recipient
3. Events tab shows `PaymentReceived`, `PayeesUpdated`, `PaymentDistributed`

---

## Acceptance Criteria

1. `forge test -vvv` passes all 30 tests with zero failures.
2. `Deploy.s.sol` exists and deploys correctly in dry-run mode.
3. Contract is deployed to Base Mainnet and the address is recorded.
4. Contract is source-verified on BaseScan (green checkmark).
5. Manual `cast send` + `cast call` round-trip on Base Mainnet returns correct split amounts for 3 test recipients.
6. Contract balance is zero after distribution (all ETH distributed, no dust).

---

*Plan created: 2026-04-01*
