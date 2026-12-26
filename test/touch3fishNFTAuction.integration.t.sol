// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

import {touch3fishNFT} from "../src/touch3fishNFT.sol";
import {touch3fishNFTAuction} from "../src/touch3fishNFTAuction.sol";
import {MockUSDC} from "../src/mocks/MockUSDC.sol";
import {MockV3Aggregator} from "../src/mocks/MockV3Aggregator.sol";

contract touch3fishNFTAuctionIntegrationTest is Test {
    touch3fishNFTAuction internal auction;
    touch3fishNFT internal nft;
    MockUSDC internal usdc;
    MockV3Aggregator internal ethFeed;
    MockV3Aggregator internal usdcFeed;

    address internal admin = address(0xA11CE);
    address internal seller = address(0xB0B);
    address internal bidderEth = address(0xE7);
    address internal bidderUsdc = address(0xC0);

    function setUp() public {
        vm.warp(1_700_000_000);
        nft = new touch3fishNFT();
        usdc = new MockUSDC();
        ethFeed = new MockV3Aggregator(8, 2000e8);
        usdcFeed = new MockV3Aggregator(8, 1e8);

        touch3fishNFTAuction impl = new touch3fishNFTAuction();
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), abi.encodeCall(touch3fishNFTAuction.initialize, (admin)));
        auction = touch3fishNFTAuction(address(proxy));

        vm.startPrank(admin);
        auction.setTokenOracle(address(0), address(ethFeed));
        auction.setTokenOracle(address(usdc), address(usdcFeed));
        vm.stopPrank();
    }

    function test_fullAuctionEthThenUsdcThenSettle() public {
        nft.mint(seller, 2);
        vm.prank(seller);
        nft.approve(address(auction), 2);

        vm.prank(admin);
        auction.start(seller, 2, address(nft), 100, 120, address(usdc));

        vm.deal(bidderEth, 2 ether);
        vm.prank(bidderEth);
        auction.bid{value: 1 ether}(0, 1 ether); // 2000 美元

        usdc.mint(bidderUsdc, 3000e6);
        vm.startPrank(bidderUsdc);
        usdc.approve(address(auction), 2500e6);
        auction.bid(0, 2500e6); // 2500 美元
        vm.stopPrank();

        assertEq(bidderEth.balance, 2 ether);

        vm.warp(block.timestamp + 121);

        uint256 sellerUsdcBefore = usdc.balanceOf(seller);
        auction.end(0);

        assertEq(nft.ownerOf(2), bidderUsdc);
        uint256 fee = (2500e6 * 150) / 10_000; // 2500 美元大于 1000，手续费为 150 bps
        assertEq(usdc.balanceOf(seller), sellerUsdcBefore + 2500e6 - fee);
        assertEq(usdc.balanceOf(admin), fee);
        assertEq(usdc.balanceOf(address(auction)), 0);
    }
}
