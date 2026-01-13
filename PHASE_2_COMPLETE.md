# Phase 2 Notes

## What changed

- Extracted LP token logic into `AMMERC20`
- Added a simple reentrancy lock to state-changing functions
- Packed reserves and timestamp into one storage slot
- Added flash swap callback support
- Added `skim()` and `sync()` maintenance helpers
- Added invariant tests with a bounded handler
- Enabled via-IR in `foundry.toml`

## Tests

- Unit tests for AMMPair, SimplePair, and MockERC20
- Invariant tests for reserve/balance consistency and `k` monotonicity

## Files of interest

- `src/AMMPair.sol`
- `src/AMMERC20.sol`
- `test/AMMPair.t.sol`
- `test/InvariantTest.t.sol`
- `test/handlers/PairHandler.sol`
- `foundry.toml`
