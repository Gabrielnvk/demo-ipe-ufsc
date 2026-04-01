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
