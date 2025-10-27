// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Test, console2} from "forge-std/Test.sol";
import {NFTPurchase} from "../src/NFTPurchase.sol";
import {MockERC20} from "../src/MockERC20.sol";

/// @title NFTPurchaseTest
/// @notice Comprehensive tests for NFTPurchase contract
contract NFTPurchaseTest is Test {
    NFTPurchase public nftContract;
    MockERC20 public paymentToken;
    
    address public owner = address(1);
    address public buyer = address(2);
    address public buyer2 = address(3);
    
    uint256 constant INITIAL_SUPPLY = 1_000_000 * 10**18; // 1M tokens
    uint256 constant PRICE_PER_NFT = 100 * 10**18; // 100 tokens
    
    function setUp() public {
        // Deploy payment token
        vm.prank(owner);
        paymentToken = new MockERC20("Payment Token", "PAY", INITIAL_SUPPLY);
        
        // Deploy NFT contract
        vm.prank(owner);
        nftContract = new NFTPurchase(
            "Test NFT",
            "TNFT",
            address(paymentToken),
            PRICE_PER_NFT
        );
        
        // Setup: Give buyers some tokens
        vm.startPrank(owner);
        paymentToken.transfer(buyer, 1000 * 10**18);
        paymentToken.transfer(buyer2, 1000 * 10**18);
        vm.stopPrank();
    }
    
    // ====================================================================
    // INITIAL STATE TESTS
    // ====================================================================
    
    function test_InitialState() public view {
        assertEq(address(nftContract.paymentToken()), address(paymentToken));
        assertEq(nftContract.pricePerNFT(), PRICE_PER_NFT);
        assertEq(nftContract.nextTokenId(), 0);
        assertEq(nftContract.owner(), owner);
        assertEq(nftContract.contractBalance(), 0);
    }
    
    function test_NFTMetadata() public view {
        assertEq(nftContract.name(), "Test NFT");
        assertEq(nftContract.symbol(), "TNFT");
    }
    
    // ====================================================================
    // PURCHASE TESTS
    // ====================================================================
    
    function test_Purchase() public {
        // Buyer approves contract to spend tokens
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        
        // Purchase NFT
        uint256 tokenId = nftContract.purchase();
        vm.stopPrank();
        
        // Verify NFT was minted
        assertEq(nftContract.ownerOf(tokenId), buyer);
        assertEq(tokenId, 0);
        assertEq(nftContract.nextTokenId(), 1);
        assertEq(nftContract.balanceOf(buyer), 1);
        
        // Verify payment was transferred
        assertEq(nftContract.contractBalance(), PRICE_PER_NFT);
        assertEq(paymentToken.balanceOf(buyer), 1000 * 10**18 - PRICE_PER_NFT);
    }
    
    function test_MultiplePurchases() public {
        // Buyer 1 purchases
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        uint256 tokenId1 = nftContract.purchase();
        vm.stopPrank();
        
        // Buyer 2 purchases
        vm.startPrank(buyer2);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        uint256 tokenId2 = nftContract.purchase();
        vm.stopPrank();
        
        // Verify both NFTs minted with different IDs
        assertEq(tokenId1, 0);
        assertEq(tokenId2, 1);
        assertEq(nftContract.ownerOf(0), buyer);
        assertEq(nftContract.ownerOf(1), buyer2);
        assertEq(nftContract.balanceOf(buyer), 1);
        assertEq(nftContract.balanceOf(buyer2), 1);
        
        // Verify total payments
        assertEq(nftContract.contractBalance(), PRICE_PER_NFT * 2);
        assertEq(nftContract.nextTokenId(), 2);
    }
    
    function test_SameBuyerMultiplePurchases() public {
        vm.startPrank(buyer);
        
        // Approve for multiple purchases
        paymentToken.approve(address(nftContract), PRICE_PER_NFT * 3);
        
        // Purchase 3 NFTs
        uint256 tokenId1 = nftContract.purchase();
        uint256 tokenId2 = nftContract.purchase();
        uint256 tokenId3 = nftContract.purchase();
        
        vm.stopPrank();
        
        // Verify all NFTs minted to same buyer
        assertEq(tokenId1, 0);
        assertEq(tokenId2, 1);
        assertEq(tokenId3, 2);
        assertEq(nftContract.balanceOf(buyer), 3);
        assertEq(nftContract.ownerOf(0), buyer);
        assertEq(nftContract.ownerOf(1), buyer);
        assertEq(nftContract.ownerOf(2), buyer);
        
        // Verify payment
        assertEq(nftContract.contractBalance(), PRICE_PER_NFT * 3);
        assertEq(paymentToken.balanceOf(buyer), 1000 * 10**18 - (PRICE_PER_NFT * 3));
    }
    
    function test_PurchaseEmitsEvent() public {
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        
        // Expect event emission
        vm.expectEmit(true, true, false, true);
        emit NFTPurchase.NFTPurchased(buyer, 0, PRICE_PER_NFT);
        
        nftContract.purchase();
        vm.stopPrank();
    }
    
    // ====================================================================
    // PURCHASE FAILURE TESTS
    // ====================================================================
    
    function test_PurchaseFailsWithoutApproval() public {
        vm.startPrank(buyer);
        // Don't approve - should fail
        vm.expectRevert();
        nftContract.purchase();
        vm.stopPrank();
        
        // Verify no state changes
        assertEq(nftContract.nextTokenId(), 0);
        assertEq(nftContract.balanceOf(buyer), 0);
        assertEq(nftContract.contractBalance(), 0);
    }
    
    function test_PurchaseFailsWithInsufficientApproval() public {
        vm.startPrank(buyer);
        // Approve less than price
        paymentToken.approve(address(nftContract), PRICE_PER_NFT - 1);
        
        vm.expectRevert();
        nftContract.purchase();
        vm.stopPrank();
    }
    
    function test_PurchaseFailsWithInsufficientBalance() public {
        address poorBuyer = address(4);
        
        vm.startPrank(poorBuyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        
        // poorBuyer has 0 tokens
        vm.expectRevert();
        nftContract.purchase();
        vm.stopPrank();
    }
    
    // ====================================================================
    // WITHDRAWAL TESTS
    // ====================================================================
    
    function test_Withdraw() public {
        // First, buyer purchases an NFT
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        nftContract.purchase();
        vm.stopPrank();
        
        uint256 contractBalanceBefore = nftContract.contractBalance();
        uint256 ownerBalanceBefore = paymentToken.balanceOf(owner);
        
        // Owner withdraws
        vm.prank(owner);
        nftContract.withdraw();
        
        // Verify withdrawal
        assertEq(nftContract.contractBalance(), 0);
        assertEq(paymentToken.balanceOf(owner), ownerBalanceBefore + contractBalanceBefore);
    }
    
    function test_WithdrawMultiplePayments() public {
        // Multiple buyers purchase
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT * 2);
        nftContract.purchase();
        nftContract.purchase();
        vm.stopPrank();
        
        vm.startPrank(buyer2);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        nftContract.purchase();
        vm.stopPrank();
        
        // Contract should have 3 * PRICE_PER_NFT
        assertEq(nftContract.contractBalance(), PRICE_PER_NFT * 3);
        
        uint256 ownerBalanceBefore = paymentToken.balanceOf(owner);
        
        // Owner withdraws all
        vm.prank(owner);
        nftContract.withdraw();
        
        assertEq(nftContract.contractBalance(), 0);
        assertEq(paymentToken.balanceOf(owner), ownerBalanceBefore + (PRICE_PER_NFT * 3));
    }
    
    function test_WithdrawEmitsEvent() public {
        // Setup: Make a purchase first
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        nftContract.purchase();
        vm.stopPrank();
        
        // Expect event
        vm.expectEmit(true, false, false, true);
        emit NFTPurchase.FundsWithdrawn(owner, PRICE_PER_NFT);
        
        vm.prank(owner);
        nftContract.withdraw();
    }
    
    // ====================================================================
    // WITHDRAWAL FAILURE TESTS
    // ====================================================================
    
    function test_WithdrawFailsWhenEmpty() public {
        vm.prank(owner);
        vm.expectRevert(NFTPurchase.NoFundsToWithdraw.selector);
        nftContract.withdraw();
    }
    
    function test_WithdrawFailsForNonOwner() public {
        // Buyer purchases first
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        nftContract.purchase();
        vm.stopPrank();
        
        // Non-owner tries to withdraw
        vm.prank(buyer);
        vm.expectRevert();
        nftContract.withdraw();
        
        // Verify funds still in contract
        assertEq(nftContract.contractBalance(), PRICE_PER_NFT);
    }
    
    function test_WithdrawFailsForRandomAddress() public {
        // Setup
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        nftContract.purchase();
        vm.stopPrank();
        
        // Random address tries to withdraw
        address attacker = address(5);
        vm.prank(attacker);
        vm.expectRevert();
        nftContract.withdraw();
    }
    
    // ====================================================================
    // CONSTRUCTOR VALIDATION TESTS
    // ====================================================================
    
    function test_RevertOnZeroAddressToken() public {
        vm.prank(owner);
        vm.expectRevert(NFTPurchase.ZeroAddress.selector);
        new NFTPurchase("Test", "TST", address(0), PRICE_PER_NFT);
    }
    
    function test_RevertOnZeroPrice() public {
        vm.prank(owner);
        vm.expectRevert(NFTPurchase.ZeroPrice.selector);
        new NFTPurchase("Test", "TST", address(paymentToken), 0);
    }
    
    // ====================================================================
    // VIEW FUNCTION TESTS
    // ====================================================================
    
    function test_NextTokenId() public {
        assertEq(nftContract.nextTokenId(), 0);
        
        // Purchase one
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        nftContract.purchase();
        vm.stopPrank();
        
        assertEq(nftContract.nextTokenId(), 1);
    }
    
    function test_ContractBalance() public {
        assertEq(nftContract.contractBalance(), 0);
        
        // Make purchase
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        nftContract.purchase();
        vm.stopPrank();
        
        assertEq(nftContract.contractBalance(), PRICE_PER_NFT);
        
        // Make another purchase
        vm.startPrank(buyer2);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        nftContract.purchase();
        vm.stopPrank();
        
        assertEq(nftContract.contractBalance(), PRICE_PER_NFT * 2);
    }
    
    // ====================================================================
    // ERC721 FUNCTIONALITY TESTS
    // ====================================================================
    
    function test_NFTTransfer() public {
        // Buyer purchases NFT
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        uint256 tokenId = nftContract.purchase();
        
        // Buyer transfers NFT to buyer2
        nftContract.transferFrom(buyer, buyer2, tokenId);
        vm.stopPrank();
        
        // Verify transfer
        assertEq(nftContract.ownerOf(tokenId), buyer2);
        assertEq(nftContract.balanceOf(buyer), 0);
        assertEq(nftContract.balanceOf(buyer2), 1);
    }
    
    function test_NFTApproval() public {
        // Buyer purchases NFT
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        uint256 tokenId = nftContract.purchase();
        
        // Buyer approves buyer2
        nftContract.approve(buyer2, tokenId);
        vm.stopPrank();
        
        // Verify approval
        assertEq(nftContract.getApproved(tokenId), buyer2);
        
        // Buyer2 can transfer
        vm.prank(buyer2);
        nftContract.transferFrom(buyer, buyer2, tokenId);
        
        assertEq(nftContract.ownerOf(tokenId), buyer2);
    }
    
    // ====================================================================
    // EDGE CASE TESTS
    // ====================================================================
    
    function test_PurchaseAfterWithdrawal() public {
        // First purchase and withdrawal
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        nftContract.purchase();
        vm.stopPrank();
        
        vm.prank(owner);
        nftContract.withdraw();
        
        assertEq(nftContract.contractBalance(), 0);
        
        // Second purchase should still work
        vm.startPrank(buyer2);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT);
        uint256 tokenId = nftContract.purchase();
        vm.stopPrank();
        
        assertEq(tokenId, 1);
        assertEq(nftContract.contractBalance(), PRICE_PER_NFT);
    }
    
    function test_LargePurchaseVolume() public {
        vm.startPrank(buyer);
        paymentToken.approve(address(nftContract), PRICE_PER_NFT * 10);
        
        for (uint256 i = 0; i < 10; i++) {
            uint256 tokenId = nftContract.purchase();
            assertEq(tokenId, i);
        }
        
        vm.stopPrank();
        
        assertEq(nftContract.balanceOf(buyer), 10);
        assertEq(nftContract.nextTokenId(), 10);
        assertEq(nftContract.contractBalance(), PRICE_PER_NFT * 10);
    }
}