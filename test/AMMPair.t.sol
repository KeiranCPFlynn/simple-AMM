// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {AMMPair, IUniswapV2Callee} from "../src/AMMPair.sol";
import {MockERC20} from "../src/MockERC20.sol";

/**
 * @title AMMPairTest
 * @notice Comprehensive unit tests for the AMMPair contract (Phase 2)
 */
contract AMMPairTest is Test {
    AMMPair public pair;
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
        pair = new AMMPair(address(token0), address(token1));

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
        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        assertEq(reserve0, 0);
        assertEq(reserve1, 0);
    }

    // ============ Add Liquidity Tests ============

    function testAddLiquidityFirst() public {
        uint256 amount0 = 10_000 * 10 ** 18;
        uint256 amount1 = 10_000 * 10 ** 18;

        vm.prank(alice);
        uint256 liquidity = pair.addLiquidity(amount0, amount1);

        uint256 expectedLiquidity = _sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY;
        assertEq(liquidity, expectedLiquidity);
        assertEq(pair.balanceOf(alice), expectedLiquidity);
        assertEq(pair.totalSupply(), expectedLiquidity + MINIMUM_LIQUIDITY);

        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        assertEq(reserve0, amount0);
        assertEq(reserve1, amount1);

        assertEq(pair.balanceOf(address(0)), MINIMUM_LIQUIDITY);
    }

    function testAddLiquiditySecond() public {
        uint256 initialAmount0 = 10_000 * 10 ** 18;
        uint256 initialAmount1 = 10_000 * 10 ** 18;

        vm.prank(alice);
        pair.addLiquidity(initialAmount0, initialAmount1);

        uint256 amount0 = 5_000 * 10 ** 18;
        uint256 amount1 = 5_000 * 10 ** 18;

        uint256 totalSupplyBefore = pair.totalSupply();

        vm.prank(bob);
        uint256 liquidity = pair.addLiquidity(amount0, amount1);

        uint256 expectedLiquidity = (amount0 * totalSupplyBefore) / initialAmount0;
        assertEq(liquidity, expectedLiquidity);
        assertEq(pair.balanceOf(bob), expectedLiquidity);
    }

    function testMinimumLiquidityLock() public {
        uint256 amount0 = 10_000 * 10 ** 18;
        uint256 amount1 = 10_000 * 10 ** 18;

        vm.prank(alice);
        pair.addLiquidity(amount0, amount1);

        assertEq(pair.balanceOf(address(0)), MINIMUM_LIQUIDITY);

        uint256 expectedTotal = _sqrt(amount0 * amount1);
        assertEq(pair.totalSupply(), expectedTotal);
    }

    // ============ Remove Liquidity Tests ============

    function testRemoveLiquidity() public {
        uint256 amount0 = 10_000 * 10 ** 18;
        uint256 amount1 = 10_000 * 10 ** 18;

        vm.prank(alice);
        uint256 liquidity = pair.addLiquidity(amount0, amount1);

        uint256 liquidityToRemove = liquidity / 2;
        uint256 totalSupplyBefore = pair.totalSupply();

        vm.prank(alice);
        (uint256 returned0, uint256 returned1) = pair.removeLiquidity(liquidityToRemove);

        uint256 expectedAmount0 = (liquidityToRemove * amount0) / totalSupplyBefore;
        uint256 expectedAmount1 = (liquidityToRemove * amount1) / totalSupplyBefore;

        assertApproxEqAbs(returned0, expectedAmount0, 10);
        assertApproxEqAbs(returned1, expectedAmount1, 10);

        assertEq(pair.balanceOf(alice), liquidity - liquidityToRemove);
    }

    function testRemoveLiquidityProportional() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        vm.prank(bob);
        uint256 liquidityBob = pair.addLiquidity(5_000 * 10 ** 18, 5_000 * 10 ** 18);

        uint256 totalSupplyBefore = pair.totalSupply();

        vm.prank(bob);
        (uint256 returned0, uint256 returned1) = pair.removeLiquidity(liquidityBob);

        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        uint256 expectedAmount0 = (liquidityBob * (uint256(reserve0) + returned0)) / totalSupplyBefore;
        uint256 expectedAmount1 = (liquidityBob * (uint256(reserve1) + returned1)) / totalSupplyBefore;

        assertApproxEqAbs(returned0, expectedAmount0, 100);
        assertApproxEqAbs(returned1, expectedAmount1, 100);
    }

    // ============ Swap Tests ============

    function testSwapToken0ForToken1() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        uint256 amountIn = 100 * 10 ** 18;
        (uint112 reserve0Before, uint112 reserve1Before,) = pair.getReserves();

        uint256 amountInWithFee = amountIn * 997;
        uint256 expectedOut = (amountInWithFee * reserve1Before) / ((reserve0Before * 1000) + amountInWithFee);

        vm.prank(bob);
        token0.transfer(address(pair), amountIn);

        vm.prank(bob);
        pair.swap(0, expectedOut, bob, "");

        (uint112 reserve0After, uint112 reserve1After,) = pair.getReserves();
        assertEq(reserve0After, reserve0Before + amountIn);
        assertEq(reserve1After, reserve1Before - expectedOut);
    }

    function testSwapToken1ForToken0() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        uint256 amountIn = 100 * 10 ** 18;
        (uint112 reserve0Before, uint112 reserve1Before,) = pair.getReserves();

        uint256 amountInWithFee = amountIn * 997;
        uint256 expectedOut = (amountInWithFee * reserve0Before) / ((reserve1Before * 1000) + amountInWithFee);

        vm.prank(bob);
        token1.transfer(address(pair), amountIn);

        vm.prank(bob);
        pair.swap(expectedOut, 0, bob, "");

        (uint112 reserve0After, uint112 reserve1After,) = pair.getReserves();
        assertEq(reserve0After, reserve0Before - expectedOut);
        assertEq(reserve1After, reserve1Before + amountIn);
    }

    function testSwapIncreasesK() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        (uint112 reserve0Before, uint112 reserve1Before,) = pair.getReserves();
        uint256 kBefore = uint256(reserve0Before) * uint256(reserve1Before);

        uint256 amountIn = 100 * 10 ** 18;
        uint256 amountInWithFee = amountIn * 997;
        uint256 expectedOut = (amountInWithFee * reserve1Before) / ((reserve0Before * 1000) + amountInWithFee);

        vm.prank(bob);
        token0.transfer(address(pair), amountIn);

        vm.prank(bob);
        pair.swap(0, expectedOut, bob, "");

        (uint112 reserve0After, uint112 reserve1After,) = pair.getReserves();
        uint256 kAfter = uint256(reserve0After) * uint256(reserve1After);

        assertGt(kAfter, kBefore, "K should increase due to fees");
    }

    // ============ Reentrancy Tests ============

    function testReentrancyProtection() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        ReentrancyAttacker attacker = new ReentrancyAttacker(pair, token0, token1);
        token0.mint(address(attacker), 1000 * 10 ** 18);
        token1.mint(address(attacker), 1000 * 10 ** 18);

        vm.expectRevert("AMMPair: LOCKED");
        attacker.attack();
    }

    // ============ Skim Tests ============

    function testSkim() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        // Send excess tokens to pair
        token0.mint(address(pair), 1000 * 10 ** 18);
        token1.mint(address(pair), 500 * 10 ** 18);

        uint256 bobBalance0Before = token0.balanceOf(bob);
        uint256 bobBalance1Before = token1.balanceOf(bob);

        vm.prank(alice);
        pair.skim(bob);

        assertEq(token0.balanceOf(bob) - bobBalance0Before, 1000 * 10 ** 18);
        assertEq(token1.balanceOf(bob) - bobBalance1Before, 500 * 10 ** 18);
    }

    // ============ Sync Tests ============

    function testSync() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        // Send tokens directly (bypassing normal flow)
        token0.mint(address(pair), 1000 * 10 ** 18);
        token1.mint(address(pair), 1000 * 10 ** 18);

        (uint112 reserve0Before, uint112 reserve1Before,) = pair.getReserves();

        vm.prank(alice);
        pair.sync();

        (uint112 reserve0After, uint112 reserve1After,) = pair.getReserves();

        assertEq(reserve0After, reserve0Before + 1000 * 10 ** 18);
        assertEq(reserve1After, reserve1Before + 1000 * 10 ** 18);
    }

    // ============ Flash Swap Tests ============

    function testFlashSwap() public {
        vm.prank(alice);
        pair.addLiquidity(10_000 * 10 ** 18, 10_000 * 10 ** 18);

        FlashSwapper flashSwapper = new FlashSwapper(pair, token0, token1);
        token1.mint(address(flashSwapper), 10 * 10 ** 18); // Fee payment (token1 since we borrow token1)

        uint256 borrowAmount = 100 * 10 ** 18;

        vm.prank(address(flashSwapper));
        flashSwapper.executeFlashSwap(borrowAmount);

        // Verify flash swap succeeded
        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        assertGt(reserve1, 10_000 * 10 ** 18); // Reserve1 increased due to fee
    }

    // ============ ERC20 LP Token Tests ============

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

// ============ Helper Contracts for Testing ============

/**
 * @notice Contract to test reentrancy protection
 */
contract ReentrancyAttacker {
    AMMPair public pair;
    MockERC20 public token0;
    MockERC20 public token1;
    bool public attacked;

    constructor(AMMPair _pair, MockERC20 _token0, MockERC20 _token1) {
        pair = _pair;
        token0 = _token0;
        token1 = _token1;
    }

    function attack() external {
        token0.approve(address(pair), type(uint256).max);
        token1.approve(address(pair), type(uint256).max);

        // Send tokens to pair for the swap
        token0.transfer(address(pair), 10 * 10 ** 18);

        // Trigger a swap with callback to attempt reentrancy
        pair.swap(0, 5 * 10 ** 18, address(this), abi.encode("attack"));
    }

    // Attempt reentrancy during callback
    function uniswapV2Call(address, uint256, uint256, bytes calldata) external {
        if (!attacked) {
            attacked = true;
            // Try to call addLiquidity during the swap (should revert with LOCKED)
            pair.addLiquidity(10 * 10 ** 18, 10 * 10 ** 18);
        }
    }
}

/**
 * @notice Contract to test flash swaps
 */
contract FlashSwapper is IUniswapV2Callee {
    AMMPair public pair;
    MockERC20 public token0;
    MockERC20 public token1;

    constructor(AMMPair _pair, MockERC20 _token0, MockERC20 _token1) {
        pair = _pair;
        token0 = _token0;
        token1 = _token1;
    }

    function executeFlashSwap(uint256 amount) external {
        // Borrow token1
        pair.swap(0, amount, address(this), abi.encode(amount));
    }

    function uniswapV2Call(address, uint256, uint256 amount1, bytes calldata) external {
        require(msg.sender == address(pair), "Unauthorized");

        // Do something with borrowed tokens...
        // (In production, this could be arbitrage, liquidation, etc.)

        // Repay borrowed amount + 0.3% fee
        uint256 amountToRepay = (amount1 * 1000) / 997 + 1;
        token1.transfer(address(pair), amountToRepay);
    }
}
