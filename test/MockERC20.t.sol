// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Test} from "forge-std/Test.sol";
import {MockERC20} from "../src/MockERC20.sol";

/**
 * @title MockERC20Test
 * @notice Unit tests for the MockERC20 token contract
 */
contract MockERC20Test is Test {
    MockERC20 public token;
    address public alice = address(0x1);
    address public bob = address(0x2);

    function setUp() public {
        token = new MockERC20("Test Token", "TEST");
    }

    /**
     * @notice Test token initialization
     */
    function testInitialization() public view {
        assertEq(token.name(), "Test Token");
        assertEq(token.symbol(), "TEST");
        assertEq(token.decimals(), 18);
        assertEq(token.totalSupply(), 0);
    }

    /**
     * @notice Test minting tokens
     */
    function testMint() public {
        uint256 amount = 1000 * 10 ** 18;

        token.mint(alice, amount);

        assertEq(token.balanceOf(alice), amount);
        assertEq(token.totalSupply(), amount);
    }

    /**
     * @notice Test transferring tokens
     */
    function testTransfer() public {
        uint256 amount = 1000 * 10 ** 18;
        token.mint(alice, amount);

        vm.prank(alice);
        bool success = token.transfer(bob, 400 * 10 ** 18);

        assertTrue(success);
        assertEq(token.balanceOf(alice), 600 * 10 ** 18);
        assertEq(token.balanceOf(bob), 400 * 10 ** 18);
    }

    /**
     * @notice Test transfer fails with insufficient balance
     */
    function testTransferInsufficientBalance() public {
        token.mint(alice, 100 * 10 ** 18);

        vm.prank(alice);
        vm.expectRevert("MockERC20: insufficient balance");
        token.transfer(bob, 200 * 10 ** 18);
    }

    /**
     * @notice Test approval mechanism
     */
    function testApprove() public {
        uint256 amount = 1000 * 10 ** 18;

        vm.prank(alice);
        bool success = token.approve(bob, amount);

        assertTrue(success);
        assertEq(token.allowance(alice, bob), amount);
    }

    /**
     * @notice Test transferFrom with approval
     */
    function testTransferFrom() public {
        uint256 amount = 1000 * 10 ** 18;
        token.mint(alice, amount);

        vm.prank(alice);
        token.approve(bob, amount);

        vm.prank(bob);
        bool success = token.transferFrom(alice, bob, 400 * 10 ** 18);

        assertTrue(success);
        assertEq(token.balanceOf(alice), 600 * 10 ** 18);
        assertEq(token.balanceOf(bob), 400 * 10 ** 18);
        assertEq(token.allowance(alice, bob), 600 * 10 ** 18);
    }

    /**
     * @notice Test transferFrom fails with insufficient allowance
     */
    function testTransferFromInsufficientAllowance() public {
        uint256 amount = 1000 * 10 ** 18;
        token.mint(alice, amount);

        vm.prank(alice);
        token.approve(bob, 100 * 10 ** 18);

        vm.prank(bob);
        vm.expectRevert("MockERC20: insufficient allowance");
        token.transferFrom(alice, bob, 400 * 10 ** 18);
    }
}
