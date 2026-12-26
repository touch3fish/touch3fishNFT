// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @notice 本地出价用的 6 位小数 ERC20，模拟 USDC。
contract MockUSDC is ERC20 {
    uint256 public constant FAUCET_AMOUNT = 1_000_000 * 10 ** 6;

    constructor() ERC20("Mock USDC", "USDC") {
        _mint(msg.sender, 10_000_000 * 10 ** 6);
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function faucet() external {
        _mint(msg.sender, FAUCET_AMOUNT);
    }

    function decimals() public pure override returns (uint8) {
        return 6;
    }
}
