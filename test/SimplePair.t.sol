// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {SimplePair} from "../src/SimplePair.sol";
import {MockERC20} from "../src/MockERC20.sol";

/**
 * @title SimplePairTest
 * @notice Comprehensive unit tests for the SimplePair AMM contract
 */
contract SimplePairTest is Test {
    SimplePair public pair;
    MockERC20 public token0;
    MockERC20 public token1;

    address public alice = address(0x1);
    address public bob = address(0x2);
    address public charlie = address(0x3);

    uint256 constant MINIMUM_LIQUIDITY = 1000;

    function setUp() public {
        // Deploy tokens
        token0 = new MockERC20("Token A", "TKNA");
        token1 = new MockERC20("Token B", "TKNB");

        // Deploy pair
        pair = new SimplePair(address(token0), address(token1));

        // Mint tokens to test accounts
        token0.mint(alice, 100_000 * 10 ** 18);
        token1.mint(alice, 100_000 * 10 ** 18);
        token0.mint(bob, 100_000 * 10 ** 18);
        token1.mint(bob, 100_000 * 10 ** 18);
        token0.mint(charlie, 100_000 * 10 ** 18);
        token1.mint(charlie, 100_000 * 10 ** 18);

        // Approve pair to spend tokens
        vm.prank(alice);
        token0.approve(address(pair), type(uint256).max);
        vm.prank(alice);
        token1.approve(address(pair), type(uint256).max);

        vm.prank(bob);
        token0.approve(address(pair), type(uint256).max);
        vm.prank(bob);
        token1.approve(address(pair), type(uint256).max);

        vm.prank(charlie);
        token0.approve(address(pair), type(uint256).max);
        vm.prank(charlie);
        token1.approve(address(pair), type(uint256).max);
    }

    // ============ Initialization Tests ============

    function testPairInitialization() public view {
        assertEq(pair.token0(), address(token0));
        assertEq(pair.token1(), address(token1));
        assertEq(pair.totalSupply(), 0);
        (uint256 reserve0, uint256 reserve1) = pair.getReserves();
        assertEq(reserve0, 0);
        assertEq(reserve1, 0);
    }

    // ============ Add Liquidity Tests ============

    function testAddLiquidityFirst() public {
        uint256 amount0 = 10_000 * 10 ** 18;
        uint256 amount1 = 10_000 * 10 ** 18;

        vm.prank(alice);
        uint256 liquidity = pair.addLiquidity(amount0, amount1);

        // First LP gets sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY
        uint256 expectedLiquidity = _sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY;
        assertEq(liquidity, expectedLiquidity);
        assertEq(pair.balanceOf(alice), expectedLiquidity);
        assertEq(pair.totalSupply(), expectedLiquidity + MINIMUM_LIQUIDITY);

        // Check reserves
        (uint256 reserve0, uint256 reserve1) = pair.getReserves();
        assertEq(reserve0, amount0);
        assertEq(reserve1, amount1);

        // Check minimum liquidity is locked
        assertEq(pair.balanceOf(address(0)), MINIMUM_LIQUIDITY);
    }

    function testAddLiquiditySecond() public {
        // Alice adds initial liquidity
        uint256 initialAmount0 = 10_000 * 10 ** 18;
        uint256 initialAmount1 = 10_000 * 10 ** 18;

        vm.prank(alice);
        pair.addLiquidity(initialAmount0, initialAmount1);

        // Bob adds liquidity proportionally
        uint256 amount0 = 5_000 * 10 ** 18;
        uint256 amount1 = 5_000 * 10 ** 18;

        // Get total supply before Bob adds
        uint256 totalSupplyBefore = pair.totalSupply();

        vm.prank(bob);
        uint256 liquidity = pair.addLiquidity(amount0, amount1);

        // Bob should get proportional share
        uint256 expectedLiquidity = (amount0 * totalSupplyBefore) / initialAmount0;
        assertEq(liquidity, expectedLiquidity);
        assertEq(pair.balanceOf(bob), expectedLiquidity);
    }

    function testMinimumLiquidityLock() public {
        uint256 amount0 = 10_000 * 10 ** 18;
        uint256 amount1 = 10_000 * 10 ** 18;

        vm.prank(alice);
        pair.addLiquidity(amount0, amount1);

        // Minimum liquidity should be locked at address(0)
        assertEq(pair.balanceOf(address(0)), MINIMUM_LIQUIDITY);

        // Total supply should include minimum liquidity
        uint256 expectedTotal = _sqrt(amount0 * amount1);
        assertEq(pair.totalSupply(), expectedTotal);
    }

    function testAddLiquidityInsufficientAmounts() public {
        vm.prank(alice);
        vm.expectRevert("SimplePair: INSUFFICIENT_AMOUNTS");
        pair.addLiquidity(0, 1000);
    }

    // ============ Remove Liquidity Tests ============

    function testRemoveLiquidity() public {
        // Alice adds liquidity
        uint256 amount0 = 10_000 * 10 ** 18;
        uint256 amount1 = 10_000 * 10 ** 18;

        vm.prank(alice);
        uint256 liquidity = pair.addLiquidity(amount0, amount1);

        // Alice removes half her liquidity
        uint256 liquidityToRemove = liquidity / 2;

        // Get total supply and reserves before removal
        uint256 totalSupplyBefore = pair.totalSupply();

        vm.prank(alice);
        (uint256 returned0, uint256 returned1) = pair.removeLiquidity(liquidityToRemove);

        // Should get proportional amounts back
        uint256 expectedAmount0 = (liquidityToRemove * amount0) / totalSupplyBefore;
        uint256 expectedAmount1 = (liquidityToRemove * amount1) / totalSupplyBefore;

        // Allow for small rounding differences
        assertApproxEqAbs(returned0, expectedAmount0, 10);
        assertApproxEqAbs(returned1, expectedAmount1, 10);

        // Check LP token balance decreased
        assertEq(pair.balanceOf(alice), liquidity - liquidityToRemove);
    }

    function testRemoveLiquidityProportional() public {
        // Alice adds initial liquidity
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        // Bob adds liquidity
        vm.prank(bob);
        uint256 liquidityBob = pair.addLiquidity(5_000 * 10 ** 18, 5_000 * 10 ** 18);

        uint256 totalSupplyBefore = pair.totalSupply();

        // Bob removes all his liquidity
        vm.prank(bob);
        (uint256 returned0, uint256 returned1) = pair.removeLiquidity(liquidityBob);

        // Bob should get back proportional amounts
        (uint256 reserve0, uint256 reserve1) = pair.getReserves();
        uint256 expectedAmount0 = (liquidityBob * (reserve0 + returned0)) / totalSupplyBefore;
        uint256 expectedAmount1 = (liquidityBob * (reserve1 + returned1)) / totalSupplyBefore;

        assertApproxEqAbs(returned0, expectedAmount0, 100);
        assertApproxEqAbs(returned1, expectedAmount1, 100);
    }

    function testRemoveLiquidityInsufficientBalance() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        vm.prank(bob);
        vm.expectRevert("SimplePair: INSUFFICIENT_BALANCE");
        pair.removeLiquidity(1000);
    }

    // ============ Swap Tests ============

    function testSwapToken0ForToken1() public {
        // Alice adds liquidity
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        // Bob swaps 100 token0 for token1
        uint256 amountIn = 100 * 10 ** 18;
        (uint256 reserve0Before, uint256 reserve1Before) = pair.getReserves();

        // Calculate expected output with 0.3% fee
        uint256 amountInWithFee = amountIn * 997;
        uint256 expectedOut = (amountInWithFee * reserve1Before) / ((reserve0Before * 1000) + amountInWithFee);

        // Bob sends token0 to pair
        vm.prank(bob);
        token0.transfer(address(pair), amountIn);

        // Bob swaps
        vm.prank(bob);
        pair.swap(0, expectedOut);

        // Verify reserves changed correctly
        (uint256 reserve0After, uint256 reserve1After) = pair.getReserves();
        assertEq(reserve0After, reserve0Before + amountIn);
        assertEq(reserve1After, reserve1Before - expectedOut);
    }

    function testSwapToken1ForToken0() public {
        // Alice adds liquidity
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        // Bob swaps 100 token1 for token0
        uint256 amountIn = 100 * 10 ** 18;
        (uint256 reserve0Before, uint256 reserve1Before) = pair.getReserves();

        // Calculate expected output with 0.3% fee
        uint256 amountInWithFee = amountIn * 997;
        uint256 expectedOut = (amountInWithFee * reserve0Before) / ((reserve1Before * 1000) + amountInWithFee);

        // Bob sends token1 to pair
        vm.prank(bob);
        token1.transfer(address(pair), amountIn);

        // Bob swaps
        vm.prank(bob);
        pair.swap(expectedOut, 0);

        // Verify reserves changed correctly
        (uint256 reserve0After, uint256 reserve1After) = pair.getReserves();
        assertEq(reserve0After, reserve0Before - expectedOut);
        assertEq(reserve1After, reserve1Before + amountIn);
    }

    function testSwapIncreasesK() public {
        // Alice adds liquidity
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        (uint256 reserve0Before, uint256 reserve1Before) = pair.getReserves();
        uint256 kBefore = reserve0Before * reserve1Before;

        // Bob swaps token0 for token1
        uint256 amountIn = 100 * 10 ** 18;
        uint256 amountInWithFee = amountIn * 997;
        uint256 expectedOut = (amountInWithFee * reserve1Before) / ((reserve0Before * 1000) + amountInWithFee);

        vm.prank(bob);
        token0.transfer(address(pair), amountIn);

        vm.prank(bob);
        pair.swap(0, expectedOut);

        // K should increase due to fees
        (uint256 reserve0After, uint256 reserve1After) = pair.getReserves();
        uint256 kAfter = reserve0After * reserve1After;

        assertGt(kAfter, kBefore, "K should increase due to fees");
    }

    function testMultipleSwaps() public {
        // Alice adds liquidity
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        // Perform multiple swaps
        for (uint256 i = 0; i < 5; i++) {
            (uint256 reserve0, uint256 reserve1) = pair.getReserves();
            uint256 amountIn = 10 * 10 ** 18;
            uint256 amountInWithFee = amountIn * 997;
            uint256 expectedOut = (amountInWithFee * reserve1) / ((reserve0 * 1000) + amountInWithFee);

            vm.prank(bob);
            token0.transfer(address(pair), amountIn);

            vm.prank(bob);
            pair.swap(0, expectedOut);
        }

        // Verify pair still has reserves
        (uint256 reserve0, uint256 reserve1) = pair.getReserves();
        assertGt(reserve0, 0);
        assertGt(reserve1, 0);
    }

    function testSwapInsufficientOutputAmount() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        vm.prank(bob);
        vm.expectRevert("SimplePair: INSUFFICIENT_OUTPUT_AMOUNT");
        pair.swap(0, 0);
    }

    function testSwapInsufficientLiquidity() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        (uint256 reserve0,) = pair.getReserves();

        vm.prank(bob);
        vm.expectRevert("SimplePair: INSUFFICIENT_LIQUIDITY");
        pair.swap(reserve0, 0);
    }

    function testSwapInvalidOutputAmounts() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        vm.prank(bob);
        vm.expectRevert("SimplePair: INVALID_OUTPUT_AMOUNTS");
        pair.swap(100, 100);
    }

    function testSwapKValidation() public {
        // Alice adds liquidity
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        // Bob tries to swap without sending enough tokens (should fail K check)
        vm.prank(bob);
        token0.transfer(address(pair), 1); // Tiny amount

        vm.prank(bob);
        vm.expectRevert("SimplePair: K");
        pair.swap(0, 1000 * 10 ** 18); // Trying to get too much out
    }

    // ============ LP Token Tests ============

    function testLPTokenTransfer() public {
        vm.prank(alice);
        uint256 liquidity = pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        vm.prank(alice);
        pair.transfer(bob, liquidity / 2);

        assertEq(pair.balanceOf(alice), liquidity / 2);
        assertEq(pair.balanceOf(bob), liquidity / 2);
    }

    function testLPTokenApproveAndTransferFrom() public {
        vm.prank(alice);
        uint256 liquidity = pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        vm.prank(alice);
        pair.approve(bob, liquidity);

        vm.prank(bob);
        pair.transferFrom(alice, charlie, liquidity / 2);

        assertEq(pair.balanceOf(alice), liquidity / 2);
        assertEq(pair.balanceOf(charlie), liquidity / 2);
        assertEq(pair.allowance(alice, bob), liquidity / 2);
    }

    // ============ Helper Functions ============

    function _sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y > 3) {
            z = y;
            uint256 x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }
}
