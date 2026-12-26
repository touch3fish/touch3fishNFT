// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {touch3fishNFT} from "../src/touch3fishNFT.sol";

contract touch3fishNFTTest is Test {
    touch3fishNFT internal nft;
    address internal owner = address(this);
    address internal alice = address(0xA11CE);

    function setUp() public {
        nft = new touch3fishNFT();
    }

    function test_constructorMintsTokenOne() public view {
        assertEq(nft.ownerOf(1), owner);
        assertEq(nft.name(), "touch3fishNFT");
        assertEq(nft.symbol(), "touch3fishNFT");
    }

    function test_mintAndTransfer() public {
        nft.mint(alice, 2);
        assertEq(nft.ownerOf(2), alice);

        vm.prank(alice);
        nft.transferFrom(alice, owner, 2);
        assertEq(nft.ownerOf(2), owner);
    }

    function test_approveAndBurn() public {
        nft.approve(alice, 1);
        assertEq(nft.getApproved(1), alice);
        nft.burn(1);
        vm.expectRevert();
        nft.ownerOf(1);
    }

    function test_mintOnlyOwner() public {
        vm.prank(alice);
        vm.expectRevert();
        nft.mint(alice, 9);
    }
}
