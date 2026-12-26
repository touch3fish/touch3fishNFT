// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {touch3fishNFTAuction} from "../src/touch3fishNFTAuction.sol";
import {touch3fishNFTAuctionV2} from "../src/touch3fishNFTAuctionV2.sol";

contract Upgrade is Script {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address proxy = vm.envAddress("AUCTION_PROXY");

        vm.startBroadcast(pk);
        touch3fishNFTAuctionV2 v2 = new touch3fishNFTAuctionV2();
        touch3fishNFTAuction(proxy).upgradeToAndCall(address(v2), "");
        vm.stopBroadcast();

        console2.log("auctionV2Impl", address(v2));
        console2.log("version", touch3fishNFTAuctionV2(proxy).getVersion());
    }
}
