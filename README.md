# Simple AMM - Constant Product Market Maker

A beginner-friendly implementation of an Automated Market Maker (AMM) using the constant product formula (x * y = k), built as a portfolio project to demonstrate professional Solidity development skills.

## Overview

This project implements a minimal but complete AMM (similar to Uniswap V2) from scratch. It demonstrates:
- Core DeFi mechanics and the constant product formula
- Professional testing practices with Foundry
- Security best practices
- Clean, well-documented Solidity code

## Features

**Phase 1 (Current):**
- ✅ Add/Remove liquidity with proportional LP token distribution
- ✅ Token swaps with 0.3% fee
- ✅ Minimum liquidity lock mechanism (1000 tokens)
- ✅ Comprehensive unit testing
- ✅ Gas-optimized implementation

**Phase 2 (Planned):**
- Separate ERC20 contract for LP tokens
- Reentrancy protection
- Storage packing optimizations
- Invariant/fuzz testing
- Flash swap support

## Project Structure

```
simple-amm/
├── src/
│   ├── SimplePair.sol      # Core AMM implementation
│   └── MockERC20.sol        # Test token for development
├── test/
│   └── SimplePair.t.sol     # Unit tests
└── script/
    └── Deploy.s.sol         # Deployment script
```

## Installation

```bash
# Clone the repository
git clone <your-repo-url>
cd simple-amm

# Install dependencies
forge install

# Build the project
forge build
```

## Usage

### Running Tests

```bash
# Run all tests
forge test

# Run tests with detailed output
forge test -vvv

# Run tests with gas reporting
forge test --gas-report

# Generate coverage report
forge coverage
```

### Adding Liquidity

```solidity
// Add liquidity to the pool
uint256 liquidity = pair.addLiquidity(amount0, amount1);
```

### Removing Liquidity

```solidity
// Remove liquidity and receive tokens back
(uint256 amount0, uint256 amount1) = pair.removeLiquidity(liquidity);
```

### Swapping Tokens

```solidity
// Swap token0 for token1
pair.swap(0, amountOut);

// Swap token1 for token0
pair.swap(amountOut, 0);
```

## How It Works

### Constant Product Formula

The AMM uses the constant product formula: **x * y = k**

Where:
- `x` = reserve of token0
- `y` = reserve of token1
- `k` = constant product (only increases due to fees)

When you swap tokens, the product of reserves must remain constant (after accounting for the 0.3% fee).

### Liquidity Provider (LP) Tokens

When you add liquidity:
1. You deposit both tokens proportionally
2. You receive LP tokens representing your share
3. LP tokens can be burned to withdraw your share + accumulated fees

**First liquidity provider:** Receives `sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY` tokens

**Subsequent providers:** Receive proportional shares based on existing reserves

### Swap Pricing

Swaps maintain the constant product formula:
```
amountOut = (amountIn * 997 * reserveOut) / (reserveIn * 1000 + amountIn * 997)
```

The 0.3% fee (997/1000) accrues to liquidity providers.

## Development Roadmap

**Phase 1 - Complete!**
- [x] Project setup and configuration
- [x] MockERC20 implementation
- [x] SimplePair core implementation
- [x] Comprehensive unit tests (25 tests)
- [x] Documentation and README
- [x] CI/CD pipeline with GitHub Actions
- [ ] Phase 2 enhancements (planned)

## Testing Strategy

**Target Coverage: 80%+ for Phase 1**

Tests include:
- First and subsequent liquidity additions
- Proportional liquidity removal
- Token swaps in both directions
- Constant product formula validation
- Edge cases and error conditions

## Tech Stack

- **Solidity 0.8.30** - Smart contract language
- **Foundry** - Development framework
- **OpenZeppelin** - Standard library (forge-std)

## Learning Resources

- [Uniswap V2 Whitepaper](https://uniswap.org/whitepaper.pdf)
- [Foundry Book](https://book.getfoundry.sh/)
- [Solidity Documentation](https://docs.soliditylang.org/)

## Project Stats

- **Test Coverage:** 98.26% lines, 98.18% statements
- **Lines of Code:** 371 (285 SimplePair + 86 MockERC20)
- **Tests:** 25 passing tests (18 SimplePair + 7 MockERC20)
- **Gas Optimized:** Via Foundry optimizer (200 runs)

## License

MIT

## Author

Built as a portfolio project to demonstrate Solidity development skills for entry-level DeFi positions.

---

**Note:** This is a learning project and has not been audited. Do not use in production.
