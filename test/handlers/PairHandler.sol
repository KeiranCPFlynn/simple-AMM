// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test} from "forge-std/Test.sol";
import {AMMPair} from "../../src/AMMPair.sol";
import {MockERC20} from "../../src/MockERC20.sol";

/**
 * @title PairHandler
 * @notice Handler contract for invariant testing with bounded inputs
 * @dev Provides constrained operations for fuzzing the AMMPair contract
 */
contract PairHandler is Test {
    AMMPair public pair;
    MockERC20 public token0;
    MockERC20 public token1;

    address public currentActor;
    address[] public actors;

    uint256 public ghost_zeroForOneSwapCount;
    uint256 public ghost_oneForZeroSwapCount;
    uint256 public ghost_mintCount;
    uint256 public ghost_burnCount;

    uint256 constant MIN_AMOUNT = 1e6;
    uint256 constant MAX_AMOUNT = 1e24;

    modifier useActor(uint256 actorIndexSeed) {
        currentActor = actors[bound(actorIndexSeed, 0, actors.length - 1)];
        vm.startPrank(currentActor);
        _;
        vm.stopPrank();
    }

    constructor(AMMPair _pair, MockERC20 _token0, MockERC20 _token1) {
        pair = _pair;
        token0 = _token0;
        token1 = _token1;

        // Setup actors
        for (uint256 i = 0; i < 3; i++) {
            address actor = address(uint160(0x10000 + i));
            actors.push(actor);

            // Mint tokens
            token0.mint(actor, 1e30);
            token1.mint(actor, 1e30);

            // Approve pair
            vm.startPrank(actor);
            token0.approve(address(pair), type(uint256).max);
            token1.approve(address(pair), type(uint256).max);
            vm.stopPrank();
        }
    }

    /**
     * @notice Add liquidity with bounded amounts
     */
    function mint(uint256 actorSeed, uint256 amount0, uint256 amount1) external useActor(actorSeed) {
        amount0 = bound(amount0, MIN_AMOUNT, MAX_AMOUNT);
        amount1 = bound(amount1, MIN_AMOUNT, MAX_AMOUNT);

        try pair.addLiquidity(amount0, amount1) {
            ghost_mintCount++;
        } catch {}
    }

    /**
     * @notice Remove liquidity with bounded amount
     */
    function burn(uint256 actorSeed, uint256 liquidityPercent) external useActor(actorSeed) {
        uint256 balance = pair.balanceOf(currentActor);
        if (balance == 0) return;

        liquidityPercent = bound(liquidityPercent, 1, 100);
        uint256 liquidity = (balance * liquidityPercent) / 100;

        try pair.removeLiquidity(liquidity) {
            ghost_burnCount++;
        } catch {}
    }

    /**
     * @notice Swap token0 for token1
     */
    function swap0For1(uint256 actorSeed, uint256 amountIn) external useActor(actorSeed) {
        amountIn = bound(amountIn, MIN_AMOUNT, MAX_AMOUNT / 100);

        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        if (reserve0 == 0 || reserve1 == 0) return;

        // Calculate output
        uint256 amountInWithFee = amountIn * 997;
        uint256 amountOut = (amountInWithFee * reserve1) / ((reserve0 * 1000) + amountInWithFee);

        if (amountOut >= reserve1) return;

        token0.transfer(address(pair), amountIn);

        try pair.swap(0, amountOut, currentActor, "") {
            ghost_zeroForOneSwapCount++;
        } catch {}
    }

    /**
     * @notice Swap token1 for token0
     */
    function swap1For0(uint256 actorSeed, uint256 amountIn) external useActor(actorSeed) {
        amountIn = bound(amountIn, MIN_AMOUNT, MAX_AMOUNT / 100);

        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        if (reserve0 == 0 || reserve1 == 0) return;

        // Calculate output
        uint256 amountInWithFee = amountIn * 997;
        uint256 amountOut = (amountInWithFee * reserve0) / ((reserve1 * 1000) + amountInWithFee);

        if (amountOut >= reserve0) return;

        token1.transfer(address(pair), amountIn);

        try pair.swap(amountOut, 0, currentActor, "") {
            ghost_oneForZeroSwapCount++;
        } catch {}
    }

    /**
     * @notice Sync reserves to balances
     */
    function sync(uint256 actorSeed) external useActor(actorSeed) {
        try pair.sync() {} catch {}
    }

    /**
     * @notice Skim excess tokens
     */
    function skim(uint256 actorSeed) external useActor(actorSeed) {
        try pair.skim(currentActor) {} catch {}
    }

    /**
     * @notice Get current reserves product (K)
     */
    function getCurrentK() external view returns (uint256) {
        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        return uint256(reserve0) * uint256(reserve1);
    }
}
