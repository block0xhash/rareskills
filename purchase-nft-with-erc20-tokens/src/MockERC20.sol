// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @title MockERC20
/// @notice A simple ERC20 tokn for testing NFT purchases
/// @dev fixed supply minited to deployer at construction
contract MockERC20 is ERC20 {
    // Style Guide: Use immutable for values set once at construction
    // this saves gas by storing in contractin contract code rather than storage
    uint256 public immutable INITIAL_SUPPLY;

    constructor(string memory name_, string memory symbol_, uint256 initialSupply_) ERC20(name_, symbol_) {
        INITIAL_SUPPLY = initialSupply_;

        // Mint entire supply to deployer
        // no further miniting capability keeps int minimal
        _mint(msg.sender, initialSupply_);
    }
}
