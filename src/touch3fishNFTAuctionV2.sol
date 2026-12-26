// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {touch3fishNFTAuction} from "./touch3fishNFTAuction.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/// @title touch3fishNFTAuctionV2
/// @notice 升级目标合约：更新版本号、读取喂价小数位，并提供演示功能。
contract touch3fishNFTAuctionV2 is touch3fishNFTAuction {
    function getVersion() public pure override returns (string memory) {
        return "touch3fishNFTAuctionV2";
    }

    function newFeature() external pure returns (string memory) {
        return "This is a new feature in UUPS V2";
    }

    function _minDuration() internal pure override returns (uint256) {
        return 61;
    }

    function _priceDecimals(address feed) internal view override returns (uint8) {
        return AggregatorV3Interface(feed).decimals();
    }
}
