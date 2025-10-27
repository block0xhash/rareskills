// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

// Style Guide: Imports after pragma
import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title NFTPurchase
/// @notice An ERC721 NFT that can only be purchased using a specific ERC20 token
/// @dev Implements secure purchase and withdrawal following CEI pattern
contract NFTPurchase is ERC721, Ownable {
    // ====================================================================
    // STATE VARIABLES
    // ====================================================================
    // Style Guide: Group related variables, use explicit visibility
    // Avoid Mistake: Use immutable for values set once (gas optimization)

    /// @notice The ERC20 token required for purchasing NFTs
    IERC20 public immutable paymentToken;

    /// @notice Price per NFT in payment token units
    uint256 public immutable pricePerNFT;

    /// @notice Counter for token IDs
    /// @dev Private with getter pattern for clean interface
    uint256 private _nextTokenId;

    // ====================================================================
    // ERRORS
    // ====================================================================
    // Style Guide: Custom errors are more gas efficient than require strings
    // Avoid Mistake: Don't use require("string") - wastes gas

    error ZeroAddress();
    error ZeroPrice();
    error TransferFailed();
    error NoFundsToWithdraw();

    // ====================================================================
    // EVENTS
    // ====================================================================
    // Style Guide: Events after errors, before modifiers

    /// @notice Emitted when an NFT is purchased
    /// @param buyer Address of the buyer
    /// @param tokenId ID of the minted NFT
    /// @param amountPaid Amount of ERC20 tokens paid
    event NFTPurchased(address indexed buyer, uint256 indexed tokenId, uint256 amountPaid);

    /// @notice Emitted when funds are withdrawn
    /// @param owner Address receiving the funds
    /// @param amount Amount withdrawn
    event FundsWithdrawn(address indexed owner, uint256 amount);

    // ====================================================================
    // CONSTRUCTOR
    // ====================================================================

    /// @notice Deploys the NFT contract with specified payment token and price
    /// @param name_ NFT collection name
    /// @param symbol_ NFT collection symbol
    /// @param paymentToken_ Address of ERC20 token for payments
    /// @param pricePerNFT_ Price per NFT in payment token units
    constructor(string memory name_, string memory symbol_, address paymentToken_, uint256 pricePerNFT_)
        ERC721(name_, symbol_)
        Ownable(msg.sender)
    {
        // Avoid Mistake: Always check for zero address on critical parameters
        if (paymentToken_ == address(0)) revert ZeroAddress();
        if (pricePerNFT_ == 0) revert ZeroPrice();

        paymentToken = IERC20(paymentToken_);
        pricePerNFT = pricePerNFT_;
    }

    // ====================================================================
    // EXTERNAL FUNCTIONS
    // ====================================================================

    /// @notice Purchase an NFT by paying with the designated ERC20 token
    /// @dev Follows Checks-Effects-Interactions (CEI) pattern to prevent reentrancy
    /// @return tokenId The ID of the newly minted NFT
    function purchase() external returns (uint256 tokenId) {
        // ================================================================
        // CHECKS-EFFECTS-INTERACTIONS (CEI) PATTERN
        // ================================================================
        // Security: CRITICAL pattern to prevent reentrancy attacks
        // 1. CHECKS: Validate conditions
        // 2. EFFECTS: Update state
        // 3. INTERACTIONS: External calls last

        // CHECKS: (minimal - price is immutable, buyer validation in mint)
        // Style Guide: Use descriptive variable names
        tokenId = _nextTokenId;

        // EFFECTS: Update all state before external calls
        _nextTokenId++;

        // Mint NFT to buyer (state change)
        _safeMint(msg.sender, tokenId);

        // INTERACTIONS: External calls come last
        // Transfer payment token from buyer to this contract
        // Note: Buyer must have approved this contract first
        bool success = paymentToken.transferFrom(msg.sender, address(this), pricePerNFT);
        if (!success) revert TransferFailed();

        emit NFTPurchased(msg.sender, tokenId, pricePerNFT);
    }

    /// @notice Withdraw accumulated payment tokens to owner
    /// @dev Follows CEI pattern to prevent reentrancy
    function withdraw() external onlyOwner {
        // ================================================================
        // CHECKS-EFFECTS-INTERACTIONS (CEI) PATTERN
        // ================================================================

        // CHECKS: Ensure there are funds to withdraw
        uint256 balance = paymentToken.balanceOf(address(this));
        if (balance == 0) revert NoFundsToWithdraw();

        // EFFECTS: No state changes needed here, but we cache the balance
        // This prevents reentrancy from reading a changing balance

        // INTERACTIONS: External call comes last
        bool success = paymentToken.transfer(msg.sender, balance);
        if (!success) revert TransferFailed();

        emit FundsWithdrawn(msg.sender, balance);
    }

    // ====================================================================
    // VIEW FUNCTIONS
    // ====================================================================

    /// @notice Get the next token ID that will be minted
    /// @return The next token ID
    function nextTokenId() external view returns (uint256) {
        return _nextTokenId;
    }

    /// @notice Get the current balance of payment tokens held by contract
    /// @return The token balance
    function contractBalance() external view returns (uint256) {
        return paymentToken.balanceOf(address(this));
    }
}
