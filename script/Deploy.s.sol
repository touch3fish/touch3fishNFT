// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

import {touch3fishNFT} from "../src/touch3fishNFT.sol";
import {touch3fishNFTAuction} from "../src/touch3fishNFTAuction.sol";
import {MockUSDC} from "../src/mocks/MockUSDC.sol";
import {MockV3Aggregator} from "../src/mocks/MockV3Aggregator.sol";

contract Deploy is Script {
    address internal constant SEPOLIA_ETH_USD = 0x694AA1769357215DE4FAC081bf1f309aDC325306;
    address internal constant SEPOLIA_USDC_USD = 0xA2F78ab2355fe2f984D808B5CeE7FD0A93D5270E;
    address internal constant SEPOLIA_USDC = 0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);

        vm.startBroadcast(pk);

        touch3fishNFT nft = new touch3fishNFT();
        touch3fishNFTAuction impl = new touch3fishNFTAuction();
        ERC1967Proxy proxy =
            new ERC1967Proxy(address(impl), abi.encodeCall(touch3fishNFTAuction.initialize, (deployer)));
        touch3fishNFTAuction auction = touch3fishNFTAuction(address(proxy));

        address usdc;
        address ethFeed;
        address usdcFeed;

        if (block.chainid == 11155111) {
            usdc = SEPOLIA_USDC;
            ethFeed = SEPOLIA_ETH_USD;
            usdcFeed = SEPOLIA_USDC_USD;
        } else {
            MockUSDC mockUsdc = new MockUSDC();
            MockV3Aggregator mockEth = new MockV3Aggregator(8, 2000e8);
            MockV3Aggregator mockUsdcFeed = new MockV3Aggregator(8, 1e8);
            usdc = address(mockUsdc);
            ethFeed = address(mockEth);
            usdcFeed = address(mockUsdcFeed);
        }

        auction.setTokenOracle(address(0), ethFeed);
        auction.setTokenOracle(usdc, usdcFeed);

        vm.stopBroadcast();

        console2.log("touch3fishNFT", address(nft));
        console2.log("auctionImpl", address(impl));
        console2.log("auctionProxy", address(proxy));
        console2.log("usdc", usdc);
        console2.log("ethFeed", ethFeed);
        console2.log("usdcFeed", usdcFeed);
    }
}
