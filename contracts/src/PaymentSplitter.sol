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
