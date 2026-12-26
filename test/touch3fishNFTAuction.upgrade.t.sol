// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

import {touch3fishNFT} from "../src/touch3fishNFT.sol";
import {touch3fishNFTAuction} from "../src/touch3fishNFTAuction.sol";
import {touch3fishNFTAuctionV2} from "../src/touch3fishNFTAuctionV2.sol";
import {MockUSDC} from "../src/mocks/MockUSDC.sol";
import {MockV3Aggregator} from "../src/mocks/MockV3Aggregator.sol";

contract touch3fishNFTAuctionUpgradeTest is Test {
    touch3fishNFTAuction internal auction;
    touch3fishNFT internal nft;
    MockUSDC internal usdc;
    MockV3Aggregator internal ethFeed;
    MockV3Aggregator internal usdcFeed;

    address internal admin = address(0xA11CE);
    address internal seller = address(0xB0B);
    address internal bidder = address(0xB0123);

    function setUp() public {
        vm.warp(1_700_000_000);
        nft = new touch3fishNFT();
        usdc = new MockUSDC();
        ethFeed = new MockV3Aggregator(8, 2000e8);
        usdcFeed = new MockV3Aggregator(8, 1e8);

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
        nft.approve(address(auction), 2);
        vm.deal(bidder, 5 ether);
    }

    function test_nonOwnerCannotUpgrade() public {
        touch3fishNFTAuctionV2 v2 = new touch3fishNFTAuctionV2();
        vm.prank(seller);
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, seller));
        auction.upgradeToAndCall(address(v2), "");
    }

    function test_upgradeKeepsAuctionAndEnablesV2() public {
        vm.prank(admin);
        auction.start(seller, 2, address(nft), 100, 3600, address(usdc));
        vm.prank(bidder);
        auction.bid{value: 1 ether}(0, 1 ether);

        touch3fishNFTAuctionV2 v2 = new touch3fishNFTAuctionV2();
        vm.prank(admin);
        auction.upgradeToAndCall(address(v2), "");

        touch3fishNFTAuctionV2 upgraded = touch3fishNFTAuctionV2(address(auction));
        assertEq(upgraded.getVersion(), "touch3fishNFTAuctionV2");
        assertEq(upgraded.newFeature(), "This is a new feature in UUPS V2");
        assertEq(upgraded.auctionId(), 1);
        (,,,,, address highestBidder,,,, uint256 highestBid,,) = upgraded.auctions(0);
        assertEq(highestBidder, bidder);
        assertEq(highestBid, 1 ether);
        assertEq(nft.ownerOf(2), address(auction));

        nft.mint(seller, 3);
        vm.prank(seller);
        nft.approve(address(auction), 3);
        vm.prank(admin);
        vm.expectRevert(touch3fishNFTAuction.InvalidDuration.selector);
        upgraded.start(seller, 3, address(nft), 100, 60, address(usdc));

        vm.prank(admin);
        upgraded.start(seller, 3, address(nft), 100, 61, address(usdc));
        assertEq(upgraded.auctionId(), 2);
    }

    function test_upgradeAndSetNewOracle() public {
        vm.prank(admin);
        auction.start(seller, 2, address(nft), 100, 3600, address(usdc));

        touch3fishNFTAuctionV2 v2 = new touch3fishNFTAuctionV2();
        vm.prank(admin);
        auction.upgradeToAndCall(address(v2), "");

        touch3fishNFTAuctionV2 upgraded = touch3fishNFTAuctionV2(address(auction));
        MockV3Aggregator newEthFeed = new MockV3Aggregator(8, 4000e8);
        vm.prank(admin);
        upgraded.setTokenOracle(address(0), address(newEthFeed));
        assertEq(upgraded.getPriceInDollar(address(0)), 4000e8);
    }
}
