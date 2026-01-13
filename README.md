# Simple AMM (Constant Product)

A small Solidity AMM project modeled after a Uniswap V2-style constant product pair. It includes a minimal pair for learning and a more complete pair with common production patterns.

## Overview

This repo contains two implementations:
- **SimplePair**: a minimal constant product AMM used as a baseline.
- **AMMPair**: a more complete version with reentrancy protection, storage packing, flash swap callbacks, and maintenance helpers.

The focus is clarity and correctness over feature breadth.

## Features

- Add/remove liquidity with proportional LP minting/burning
- Constant product swaps with 0.3% fee
- Minimum liquidity lock
- Reentrancy guard for state-changing functions
- Reserve storage packing (uint112/uint32)
- Flash swap callback hook
- `skim()` and `sync()` maintenance functions
- Unit tests and invariant tests

## Project Structure

```
simple-amm/
├── src/
│   ├── AMMPair.sol          # Full-featured pair
│   ├── AMMERC20.sol         # LP token implementation
│   ├── SimplePair.sol       # Minimal pair
│   └── MockERC20.sol        # Test token
├── test/
│   ├── AMMPair.t.sol        # Unit tests for AMMPair
│   ├── SimplePair.t.sol     # Unit tests for SimplePair
│   ├── MockERC20.t.sol      # ERC20 tests
│   ├── InvariantTest.t.sol  # Invariant tests
│   └── handlers/
│       └── PairHandler.sol  # Bounded fuzzing handler
└── script/
    └── Deploy.s.sol         # Deployment script
```

## Installation

```bash
git clone <your-repo-url>
cd simple-amm
forge install
forge build
```

## Usage

### Running Tests

```bash
forge test
forge test -vvv
forge test --gas-report
forge coverage
```

### Adding Liquidity

```solidity
uint256 liquidity = pair.addLiquidity(amount0, amount1);
```

### Removing Liquidity

```solidity
(uint256 amount0, uint256 amount1) = pair.removeLiquidity(liquidity);
```

### Swapping Tokens

```solidity
pair.swap(0, amountOut, to, "");
pair.swap(amountOut, 0, to, "");
```

## How It Works

### Constant Product Formula

The AMM uses the constant product formula: `x * y = k`.

Swaps apply a 0.3% fee and keep the product from decreasing:

```
amountOut = (amountIn * 997 * reserveOut) / (reserveIn * 1000 + amountIn * 997)
```

### Liquidity Provider (LP) Tokens

- The first LP receives `sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY`.
- Later LPs receive proportional shares based on existing reserves.

## Testing Notes

- Unit tests cover liquidity flows, swaps, and edge cases.
- Invariant tests check reserve/balance consistency and `k` monotonicity under fuzzed inputs.

## Tech Stack

- Solidity 0.8.30
- Foundry (forge + forge-std)

## License

MIT

## Author

Built as a small demo project to practice Solidity and AMM mechanics.

---

**Note:** This is a learning project and has not been audited. Do not use in production.
