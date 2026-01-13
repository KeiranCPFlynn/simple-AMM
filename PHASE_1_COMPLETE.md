# Phase 1 Notes

## What shipped

- SimplePair AMM with constant product swaps and a 0.3% fee
- Minimum liquidity lock
- Inline LP token accounting
- MockERC20 test token
- Unit tests covering liquidity flows, swaps, and error cases
- Deployment script and CI workflow

## How to run

```bash
forge test
forge test -vvv
forge test --gas-report
forge coverage
```

## Optional next steps

- Extract LP token into a standalone ERC20 (AMMERC20)
- Add reentrancy protection to state-changing functions
- Pack reserves into a single storage slot
- Add `skim()` and `sync()` helpers
- Add flash swap callback support
- Add invariant tests with a handler

## References

- Foundry invariant testing: https://book.getfoundry.sh/forge/invariant-testing
- Storage layout: https://docs.soliditylang.org/en/latest/internals/layout_in_storage.html
- Reentrancy: https://consensys.github.io/smart-contract-best-practices/attacks/reentrancy/
