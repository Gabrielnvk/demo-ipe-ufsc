# Phase 1 Research: Contract Foundation

Research date: 2026-04-01
Phase: 01 — Contract Foundation
Project: Demo IPE UFSC — Payment Splitter on Base Mainnet

---

## 1. OpenZeppelin v5 Imports for Foundry

OpenZeppelin Contracts v5.x (current line: ^5.6.0, pin to v5.2.0+ per STACK.md) changed the API from v4. The two modules we need:

### Ownable

```solidity
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
```

**v5 breaking change:** The constructor now requires an explicit `initialOwner` argument. There is no implicit `msg.sender` default.

```solidity
contract PaymentSplitter is Ownable {
    constructor(address initialOwner) Ownable(initialOwner) {}
}
```

Key functions inherited: `owner()`, `onlyOwner` modifier, `renounceOwnership()`, `transferOwnership(address)`.

### ReentrancyGuard

```solidity
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
```

**v5 API:** Constructor takes no arguments (same as v4). Provides the `nonReentrant` modifier.

```solidity
contract PaymentSplitter is Ownable, ReentrancyGuard {
    constructor(address initialOwner) Ownable(initialOwner) {}
    // ReentrancyGuard has no constructor args in v5
}
```

### Installation via Foundry

```bash
forge install OpenZeppelin/openzeppelin-contracts@v5.2.0 --no-commit
```

Remapping in `remappings.txt`:
```
@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/
```

### Note on PaymentSplitter removal

OpenZeppelin had a `PaymentSplitter.sol` in v4. It was **removed in v5**. We are building a custom one from scratch, which is the entire point of this demo.

---

## 2. Push-Based Payment Distribution Pattern

The requirements specify a **push-based distribution** model: the owner calls `distribute()` and the contract sends ETH to all recipients in a single transaction.

### Pattern

```solidity
function distribute() external onlyOwner nonReentrant {
    uint256 balance = address(this).balance;
    require(balance > 0, "No ETH to distribute");
    require(payees.length > 0, "No payees configured");

    uint256 distributed = 0;
    for (uint256 i = 0; i < payees.length; i++) {
        uint256 amount = (balance * shares[payees[i]]) / TOTAL_SHARES;
        if (i == payees.length - 1) {
            // Last recipient gets remainder (dust handling)
            amount = balance - distributed;
        }
        distributed += amount;
        (bool success, ) = payees[i].call{value: amount}("");
        require(success, "Transfer failed");
    }
}
```

### Key design decisions

1. **Push over pull for demo clarity:** The requirements (CORE-04) explicitly ask for owner-triggered push distribution. Pull is safer in production but push is more visual and instructive for a university demo -- the owner clicks "Distribute" and everyone gets paid in one tx.

2. **ReentrancyGuard is essential:** In a push loop, a malicious recipient contract could re-enter `distribute()`. The `nonReentrant` modifier (SEC-02) prevents this.

3. **Checks-Effects-Interactions:** Even with `nonReentrant`, follow the pattern. The balance snapshot is taken once at the top; individual transfers use the pre-computed amounts.

4. **`call{value}` over `transfer`:** The 2300 gas stipend of `transfer()` can fail on L2s and with account abstraction. Always use `call` and check the boolean.

5. **Fail-fast on transfer failure:** If any recipient's transfer fails (e.g., contract without `receive()`), the entire distribution reverts. This is acceptable for a demo with EOA recipients. A production system might skip failed transfers.

### Risk: Gas with many recipients

The loop iterates over all payees in one tx. With MAX_RECIPIENTS = 10 (per PITFALLS.md recommendation), this is safe. Each ETH transfer costs ~21000 gas base + overhead, so 10 recipients is well under block gas limits.

---

## 3. Basis Points Math and Dust Handling

### Basis points (bps)

Use 10000 basis points = 100%. This gives 0.01% precision, sufficient for the demo.

```solidity
uint256 public constant TOTAL_SHARES = 10000; // 100% in basis points
```

Shares must sum to exactly 10000 (SEC-05):

```solidity
function setPayees(address[] calldata _payees, uint256[] calldata _shares) external onlyOwner {
    require(_payees.length == _shares.length, "Length mismatch");
    require(_payees.length > 0, "Empty payees");
    require(_payees.length <= MAX_RECIPIENTS, "Too many payees");

    uint256 totalShares = 0;
    for (uint256 i = 0; i < _shares.length; i++) {
        require(_shares[i] > 0, "Share must be > 0");
        require(_payees[i] != address(0), "Zero address");
        totalShares += _shares[i];
    }
    require(totalShares == TOTAL_SHARES, "Shares must sum to 10000");
    // ... store payees and shares
}
```

### Dust handling (CORE-06)

Integer division causes rounding loss. Strategy: compute amounts for recipients 0..N-2 using the formula, then give the last recipient `balance - distributed` (the remainder).

Example with 3 recipients at 3333, 3333, 3334 bps and 1 ETH:
- Recipient 0: `1e18 * 3333 / 10000 = 333300000000000000`
- Recipient 1: `1e18 * 3333 / 10000 = 333300000000000000`
- Recipient 2: `1e18 - 333300000000000000 - 333300000000000000 = 333400000000000000`
- Total: exactly 1e18. No dust left in contract.

This ensures **every wei is distributed** (CORE-06).

---

## 4. Foundry Project Structure and Test Patterns

### Project structure (per STACK.md)

```
contracts/
  foundry.toml
  remappings.txt
  src/
    PaymentSplitter.sol
  test/
    PaymentSplitter.t.sol
  script/
    Deploy.s.sol
  lib/
    forge-std/
    openzeppelin-contracts/
```

### Initialization commands

```bash
cd /Users/gabrielnovak/demo-ipe-ufsc
forge init contracts --no-commit
cd contracts
forge install OpenZeppelin/openzeppelin-contracts@v5.2.0 --no-commit
```

Remove the boilerplate files that `forge init` creates:
```bash
rm src/Counter.sol test/Counter.t.sol script/Counter.s.sol
```

### Test patterns (forge-std v1.9.x)

```solidity
import {Test, console} from "forge-std/Test.sol";
import {PaymentSplitter} from "../src/PaymentSplitter.sol";

contract PaymentSplitterTest is Test {
    PaymentSplitter public splitter;
    address public owner = address(this);
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    function setUp() public {
        splitter = new PaymentSplitter(owner);
    }

    function test_Deposit() public {
        // Send ETH using vm.deal + call
        vm.deal(owner, 1 ether);
        (bool success, ) = address(splitter).call{value: 1 ether}("");
        assertTrue(success);
        assertEq(address(splitter).balance, 1 ether);
    }

    function test_OnlyOwnerCanSetPayees() public {
        address[] memory payees = new address[](1);
        uint256[] memory shares = new uint256[](1);
        payees[0] = alice;
        shares[0] = 10000;

        vm.prank(alice); // impersonate non-owner
        vm.expectRevert(); // OZ v5 Ownable reverts with OwnableUnauthorizedAccount
        splitter.setPayees(payees, shares);
    }
}
```

Key forge-std cheatcodes used:
- `vm.deal(address, uint256)` -- set ETH balance
- `vm.prank(address)` -- impersonate caller for next call
- `vm.expectRevert()` -- expect the next call to revert
- `makeAddr(string)` -- deterministic address from label
- `assertEq`, `assertTrue` -- assertions

### Running tests

```bash
cd contracts
forge test -vvv
```

---

## 5. Forge Script Deployment to Base Mainnet with Verification

### Deploy.s.sol pattern

```solidity
import {Script, console} from "forge-std/Script.sol";
import {PaymentSplitter} from "../src/PaymentSplitter.sol";

contract DeployScript is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        vm.startBroadcast(deployerPrivateKey);
        PaymentSplitter splitter = new PaymentSplitter(deployer);
        console.log("PaymentSplitter deployed at:", address(splitter));
        vm.stopBroadcast();
    }
}
```

### foundry.toml configuration for Base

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

### Deployment commands

```bash
# Dry run first (no --broadcast)
forge script script/Deploy.s.sol:DeployScript \
  --rpc-url base_mainnet \
  -vvvv

# Actual deployment with verification
forge script script/Deploy.s.sol:DeployScript \
  --rpc-url base_mainnet \
  --broadcast \
  --verify \
  -vvvv
```

### Manual verification fallback

```bash
forge verify-contract <DEPLOYED_ADDRESS> src/PaymentSplitter.sol:PaymentSplitter \
  --chain 8453 \
  --etherscan-api-key $BASESCAN_API_KEY \
  --constructor-args $(cast abi-encode "constructor(address)" <OWNER_ADDRESS>)
```

### Environment variables needed (.env)

```
PRIVATE_KEY=0x...          # Deployer wallet private key
BASE_MAINNET_RPC_URL=https://mainnet.base.org
BASESCAN_API_KEY=...       # From https://basescan.org/myapikey
```

Load with: `source .env` before running forge commands. Never commit `.env`.

---

## 6. Summary of Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Distribution model | Push (owner-triggered) | Requirements specify CORE-04; more visual for demo |
| Share system | Basis points (10000 = 100%) | SEC-05 requires sum to 10000; 0.01% precision |
| Dust handling | Last recipient gets remainder | CORE-06; guarantees zero dust left in contract |
| Max recipients | 10 | PITFALLS.md recommendation; prevents gas issues |
| OZ version | v5.2.0+ (^5.6.0 compatible) | Current major line; v4 is deprecated |
| Solidity version | 0.8.28 | Latest stable; Shanghai EVM for Base |
| Transfer method | `call{value}` | Safe on L2; no 2300 gas stipend issue |
| Ownable constructor | Explicit `initialOwner` param | OZ v5 requirement (breaking change from v4) |

---

*Research completed: 2026-04-01*
