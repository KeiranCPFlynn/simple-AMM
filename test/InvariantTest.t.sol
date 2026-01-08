// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {AMMPair} from "../src/AMMPair.sol";
import {MockERC20} from "../src/MockERC20.sol";
import {PairHandler} from "./handlers/PairHandler.sol";

/**
 * @title InvariantTest
 * @notice Invariant tests for AMMPair contract
 * @dev Tests critical invariants that should never be violated
 */
contract InvariantTest is Test {
    AMMPair public pair;
    MockERC20 public token0;
    MockERC20 public token1;
    PairHandler public handler;

    uint256 internal initialK;

    function setUp() public {
        // Deploy tokens
        token0 = new MockERC20("Token A", "TKNA");
        token1 = new MockERC20("Token B", "TKNB");

        // Deploy pair
        pair = new AMMPair(address(token0), address(token1));

        // Deploy handler
        handler = new PairHandler(pair, token0, token1);

        // Target handler for invariant testing
        targetContract(address(handler));

        // Exclude pair and tokens from being fuzzed directly
        excludeContract(address(pair));
        excludeContract(address(token0));
        excludeContract(address(token1));

        // Add initial liquidity to establish K
        address setupUser = address(0x999);
        token0.mint(setupUser, 1_000_000 * 10 ** 18);
        token1.mint(setupUser, 1_000_000 * 10 ** 18);

        vm.startPrank(setupUser);
        token0.approve(address(pair), type(uint256).max);
        token1.approve(address(pair), type(uint256).max);
        pair.addLiquidity(100_000 * 10 ** 18, 100_000 * 10 ** 18);
        vm.stopPrank();

        initialK = handler.getCurrentK();
    }

    /**
     * @notice Invariant: Reserves must always match actual token balances
     * @dev This ensures reserves are properly updated after every operation
     */
    function invariant_reservesMatchBalances() public view {
        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();

        uint256 balance0 = token0.balanceOf(address(pair));
        uint256 balance1 = token1.balanceOf(address(pair));

        assertEq(reserve0, balance0, "Reserve0 should match token0 balance");
        assertEq(reserve1, balance1, "Reserve1 should match token1 balance");
    }

    /**
     * @notice Invariant: K (product of reserves) should never decrease
     * @dev K can only increase due to trading fees (0.3%)
     */
    function invariant_kNeverDecreases() public view {
        uint256 currentK = handler.getCurrentK();

        assertGe(currentK, initialK, "K should never decrease (only increase from fees)");
    }

    /**
     * @notice Invariant: Total LP supply must be consistent with reserves
     * @dev Ensures LP tokens accurately represent pool ownership
     */
    function invariant_totalSupplyConsistent() public view {
        uint256 totalSupply = pair.totalSupply();

        if (totalSupply == 0) {
            (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
            assertEq(reserve0, 0, "If no LP tokens, reserve0 should be 0");
            assertEq(reserve1, 0, "If no LP tokens, reserve1 should be 0");
        } else {
            // Total supply should be at least MINIMUM_LIQUIDITY if any liquidity exists
            assertGe(totalSupply, 1000, "Total supply should be >= MINIMUM_LIQUIDITY");
        }
    }

    /**
     * @notice Log statistics after invariant tests complete
     */
    function invariant_callSummary() public view {
        console.log("\n=== Invariant Test Statistics ===");
        console.log("Mint calls:", handler.ghost_mintCount());
        console.log("Burn calls:", handler.ghost_burnCount());
        console.log("Swap 0->1 calls:", handler.ghost_zeroForOneSwapCount());
        console.log("Swap 1->0 calls:", handler.ghost_oneForZeroSwapCount());
        console.log("Current K:", handler.getCurrentK());
        console.log("Initial K:", initialK);
        console.log("K increase:", handler.getCurrentK() - initialK);
        console.log("Total LP supply:", pair.totalSupply());
        (uint112 r0, uint112 r1,) = pair.getReserves();
        console.log("Reserve0:", r0);
        console.log("Reserve1:", r1);
    }
}
