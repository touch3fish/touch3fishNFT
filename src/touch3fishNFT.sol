// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title touch3fishNFT
/// @notice 拍卖市场使用的 ERC721 合约，所有者可以铸造和销毁。
contract touch3fishNFT is ERC721, Ownable {
    error NotTokenOwner();

    constructor() ERC721("touch3fishNFT", "touch3fishNFT") Ownable(msg.sender) {
        _mint(msg.sender, 1);
    }

    function mint(address to, uint256 tokenId) external onlyOwner {
        _safeMint(to, tokenId);
    }

    function burn(uint256 tokenId) external onlyOwner {
        if (msg.sender != ownerOf(tokenId)) revert NotTokenOwner();
        _burn(tokenId);
    }
}
