// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test, console2} from "forge-std/Test.sol";
import {MockERC20} from "../src/MockERC20.sol";

/// @title MockERC20Test
/// @notice Tests for MockERC20 contract
contract MockERC20Test is Test {
    MockERC20 public token;

    address public owner = address(1);
    address public user1 = address(2);
    address public user2 = address(3);

    uint256 constant INITIAL_SUPPLY = 1_000_000 * 10 ** 18; // 1M tokens

    function setUp() public {
        vm.prank(owner);
        token = new MockERC20("Test Token", "TEST", INITIAL_SUPPLY);
    }

    function test_InitialState() public view {
        assertEq(token.name(), "Test Token");
        assertEq(token.symbol(), "TEST");
        assertEq(token.decimals(), 18);
        assertEq(token.totalSupply(), INITIAL_SUPPLY);
        assertEq(token.INITIAL_SUPPLY(), INITIAL_SUPPLY);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY);
    }

    function test_Transfer() public {
        vm.prank(owner);
        bool success = token.transfer(user1, 1000 * 10 ** 18);

        assertTrue(success);
        assertEq(token.balanceOf(user1), 1000 * 10 ** 18);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY - 1000 * 10 ** 18);
    }

    function test_Approve() public {
        vm.prank(owner);
        bool success = token.approve(user1, 500 * 10 ** 18);

        assertTrue(success);
        assertEq(token.allowance(owner, user1), 500 * 10 ** 18);
    }

    function test_TransferFrom() public {
        // Owner approves user1 to spend tokens
        vm.prank(owner);
        token.approve(user1, 500 * 10 ** 18);

        // User1 transfers from owner to user2
        vm.prank(user1);
        bool success = token.transferFrom(owner, user2, 300 * 10 ** 18);

        assertTrue(success);
        assertEq(token.balanceOf(user2), 300 * 10 ** 18);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY - 300 * 10 ** 18);
        assertEq(token.allowance(owner, user1), 200 * 10 ** 18);
    }

    function test_TransferFailsInsufficientBalance() public {
        vm.prank(user1);
        vm.expectRevert();
        token.transfer(user2, 1000 * 10 ** 18); // user1 has no tokens
    }

    function test_TransferFromFailsInsufficientAllowance() public {
        vm.prank(user1);
        vm.expectRevert();
        token.transferFrom(owner, user2, 100 * 10 ** 18); // No allowance
    }

    function test_ImmutableInitialSupply() public view {
        // Verify INITIAL_SUPPLY is set and immutable
        assertEq(token.INITIAL_SUPPLY(), INITIAL_SUPPLY);
        assertEq(token.totalSupply(), INITIAL_SUPPLY);
    }
}
