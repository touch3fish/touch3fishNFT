// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {IERC721} from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {touch3fishNFT} from "../src/touch3fishNFT.sol";
import {touch3fishNFTAuction} from "../src/touch3fishNFTAuction.sol";
import {MockUSDC} from "../src/mocks/MockUSDC.sol";
import {MockV3Aggregator} from "../src/mocks/MockV3Aggregator.sol";

contract touch3fishNFTAuctionTest is Test {
    touch3fishNFTAuction internal auction;
    touch3fishNFT internal nft;
    MockUSDC internal usdc;
    MockV3Aggregator internal ethFeed;
    MockV3Aggregator internal usdcFeed;

    address internal admin = address(0xA11CE);
    address internal seller = address(0xB0B);
    address internal bidder1 = address(0xB0123);
    address internal bidder2 = address(0xB0124);

    int256 internal constant ETH_USD = 2000e8;
    int256 internal constant USDC_USD = 1e8;

    function setUp() public {
        vm.warp(1_700_000_000);
        nft = new touch3fishNFT();
        usdc = new MockUSDC();
        ethFeed = new MockV3Aggregator(8, ETH_USD);
        usdcFeed = new MockV3Aggregator(8, USDC_USD);

        touch3fishNFTAuction impl = new touch3fishNFTAuction();
        bytes memory initData = abi.encodeCall(touch3fishNFTAuction.initialize, (admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        auction = touch3fishNFTAuction(address(proxy));

        vm.startPrank(admin);
        auction.setTokenOracle(address(0), address(ethFeed));
        auction.setTokenOracle(address(usdc), address(usdcFeed));
        vm.stopPrank();

        nft.mint(seller, 2);
        vm.prank(seller);
        nft.setApprovalForAll(address(auction), true);

        vm.deal(seller, 20 ether);
        vm.deal(bidder1, 20 ether);
        vm.deal(bidder2, 20 ether);
        usdc.mint(bidder1, 10_000e6);
        usdc.mint(bidder2, 10_000e6);
    }

    function _start(uint256 duration, uint256 startPriceUsd) internal returns (uint256 id) {
        vm.prank(admin);
        auction.start(seller, 2, address(nft), startPriceUsd, duration, address(usdc));
        id = auction.auctionId() - 1;
    }

    function test_getVersion() public view {
        assertEq(auction.getVersion(), "touch3fishNFTAuctionV1");
    }

    function test_getPriceInDollar() public view {
        assertEq(auction.getPriceInDollar(address(0)), uint256(ETH_USD));
        assertEq(auction.getPriceInDollar(address(usdc)), uint256(USDC_USD));
    }

    function test_initializeOnlyOnce() public {
        vm.prank(admin);
        vm.expectRevert();
        auction.initialize(admin);
    }

    function test_setTokenOracleOnlyOwner() public {
        vm.prank(seller);
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, seller));
        auction.setTokenOracle(address(0), address(ethFeed));
    }

    function test_startOnlyAdmin() public {
        vm.prank(seller);
        vm.expectRevert(touch3fishNFTAuction.NotAdmin.selector);
        auction.start(seller, 2, address(nft), 1000, 3600, address(usdc));
    }

    function test_startIncrementsAuctionId() public {
        vm.prank(admin);
        auction.start(seller, 2, address(nft), 1000, 3600, address(usdc));
        assertEq(auction.auctionId(), 1);
        nft.mint(seller, 3);
        vm.prank(admin);
        auction.start(seller, 3, address(nft), 1000, 3600, address(usdc));
        assertEq(auction.auctionId(), 2);
        assertEq(nft.ownerOf(2), address(auction));
    }

    function test_startAuctionFields() public {
        uint256 id = _start(3600, 1000);
        (
            ,
            IERC721 nftContract,
            uint256 nftId,
            address sellerAddr,
            uint256 startingTime,
            address highestBidder,
            uint256 startingPriceInDollar,
            uint256 duration,
            IERC20 paymentToken,
            uint256 highestBid,
            uint256 highestBidInDollar,
            address highestBidToken
        ) = auction.auctions(id);

        assertEq(address(nftContract), address(nft));
        assertEq(nftId, 2);
        assertEq(sellerAddr, seller);
        assertGt(startingTime, 0);
        assertEq(highestBidder, address(0));
        assertEq(startingPriceInDollar, 1000e8);
        assertEq(duration, 3600);
        assertEq(address(paymentToken), address(usdc));
        assertEq(highestBid, 0);
        assertEq(highestBidInDollar, 0);
        assertEq(highestBidToken, address(0));
        assertEq(nft.ownerOf(2), address(auction));
    }

    function test_startAuctionGtDuration() public {
        uint256 id = _start(30, 100);
        vm.warp(block.timestamp + 50);
        vm.prank(seller);
        vm.expectRevert(touch3fishNFTAuction.AuctionEnded.selector);
        auction.bid{value: 1 ether}(id, 1 ether);
    }

    function test_lowStartingPrice() public {
        uint256 id = _start(3600, 2001);
        vm.prank(seller);
        vm.expectRevert(touch3fishNFTAuction.InvalidStartingPrice.selector);
        auction.bid{value: 1 ether}(id, 1 ether);
    }

    function test_bidWithETH() public {
        uint256 id = _start(3600, 100);
        vm.prank(bidder1);
        auction.bid{value: 2 ether}(id, 2 ether);

        (,,,,, address highestBidder,,,, uint256 highestBid,,) = auction.auctions(id);
        assertEq(highestBidder, bidder1);
        assertEq(highestBid, 2 ether);
        assertEq(auction.getHighestBidUsd(id), 4000e8);
    }

    function test_bidWithERC20() public {
        uint256 id = _start(3600, 100);
        vm.startPrank(bidder1);
        usdc.approve(address(auction), 2500e6);
        auction.bid(id, 2500e6);
        vm.stopPrank();

        (,,,,, address highestBidder,,,, uint256 highestBid,, address highestBidToken) = auction.auctions(id);
        assertEq(highestBidder, bidder1);
        assertEq(highestBid, 2500e6);
        assertEq(highestBidToken, address(usdc));
        assertEq(usdc.balanceOf(address(auction)), 2500e6);
    }

    function test_bidAmountMismatch() public {
        uint256 id = _start(3600, 100);
        vm.prank(bidder1);
        vm.expectRevert(touch3fishNFTAuction.AmountMismatch.selector);
        auction.bid{value: 1 ether}(id, 2 ether);
    }

    function test_bidLowerThanHighestBid() public {
        uint256 id = _start(3600, 100);
        vm.prank(bidder1);
        auction.bid{value: 2 ether}(id, 2 ether);
        vm.prank(bidder2);
        vm.expectRevert(touch3fishNFTAuction.InvalidHighestBid.selector);
        auction.bid{value: 1.2 ether}(id, 1.2 ether);
    }

    function test_outbidRefundsPreviousEthBidder() public {
        uint256 id = _start(3600, 100);
        vm.prank(bidder1);
        auction.bid{value: 2 ether}(id, 2 ether);
        assertEq(bidder1.balance, 18 ether);

        vm.prank(bidder2);
        auction.bid{value: 3 ether}(id, 3 ether);

        assertEq(bidder1.balance, 20 ether);
        assertEq(bidder2.balance, 17 ether);
        (,,,,, address highestBidder,,,, uint256 highestBid,,) = auction.auctions(id);
        assertEq(highestBidder, bidder2);
        assertEq(highestBid, 3 ether);
    }

    function test_sameBidderRaiseRefundsOwnPreviousBid() public {
        uint256 id = _start(3600, 100);
        vm.startPrank(bidder1);
        auction.bid{value: 2 ether}(id, 2 ether);
        auction.bid{value: 4 ether}(id, 4 ether);
        vm.stopPrank();

        assertEq(bidder1.balance, 16 ether);
        assertEq(address(auction).balance, 4 ether);
        (,,,,, address highestBidder,,,, uint256 highestBid,,) = auction.auctions(id);
        assertEq(highestBidder, bidder1);
        assertEq(highestBid, 4 ether);
    }

    function test_crossCurrencyUsdCompare() public {
        uint256 id = _start(3600, 100);

        vm.prank(bidder1);
        auction.bid{value: 1 ether}(id, 1 ether); // 2000 美元

        vm.startPrank(bidder2);
        usdc.approve(address(auction), 1500e6);
        vm.expectRevert(touch3fishNFTAuction.InvalidHighestBid.selector);
        auction.bid(id, 1500e6);

        usdc.approve(address(auction), 2500e6);
        auction.bid(id, 2500e6);
        vm.stopPrank();

        (,,,,, address highestBidder,,,,,,) = auction.auctions(id);
        assertEq(highestBidder, bidder2);
        assertEq(auction.getHighestBidUsd(id), 2500e8);
        assertEq(bidder1.balance, 20 ether);
        assertEq(usdc.balanceOf(address(auction)), 2500e6);
    }

    function test_isEnded() public {
        uint256 id = _start(30, 100);
        assertFalse(auction.isEnded(id));
        vm.warp(block.timestamp + 50);
        assertTrue(auction.isEnded(id));
    }

    function test_endSettlesNftAndEthPayoutWithFee() public {
        uint256 id = _start(30, 100);
        vm.prank(bidder1);
        auction.bid{value: 0.1 ether}(id, 0.1 ether); // 200 美元，对应中档手续费 200 bps

        vm.warp(block.timestamp + 31);
        uint256 sellerBefore = seller.balance;
        uint256 adminBefore = admin.balance;

        auction.end(id);

        assertEq(nft.ownerOf(2), bidder1);
        uint256 fee = (0.1 ether * 200) / 10_000;
        assertEq(seller.balance, sellerBefore + 0.1 ether - fee);
        assertEq(admin.balance, adminBefore + fee);
    }

    function test_endWithoutBidsReturnsNft() public {
        uint256 id = _start(30, 100);
        vm.warp(block.timestamp + 31);
        auction.end(id);
        assertEq(nft.ownerOf(2), seller);
    }

    function test_endBeforeExpiryReverts() public {
        uint256 id = _start(3600, 100);
        vm.expectRevert(touch3fishNFTAuction.AuctionStillActive.selector);
        auction.end(id);
    }

    function test_stalePriceReverts() public {
        uint256 id = _start(3600, 100);
        ethFeed.updateTimestamp(block.timestamp - 2 days);
        vm.prank(bidder1);
        vm.expectRevert(touch3fishNFTAuction.StalePrice.selector);
        auction.bid{value: 1 ether}(id, 1 ether);
    }

    function test_previewFeeTiers() public view {
        assertEq(auction.previewFeeBps(50e8), 250);
        assertEq(auction.previewFeeBps(100e8), 200);
        assertEq(auction.previewFeeBps(1000e8), 200);
        assertEq(auction.previewFeeBps(1001e8), 150);
    }

    function test_ownershipTransfer() public {
        address newOwner = address(0x5);
        vm.prank(admin);
        auction.transferOwnership(newOwner);
        assertEq(auction.owner(), newOwner);
    }
}
