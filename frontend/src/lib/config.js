import { getAddress } from "ethers";

export const ZERO_ADDRESS = "0x0000000000000000000000000000000000000000";

function checksum(value) {
  return getAddress(String(value).toLowerCase());
}

export const DEFAULTS = {
  rpcUrl: import.meta.env.VITE_RPC_URL || "http://127.0.0.1:8545",
  chainId: Number(import.meta.env.VITE_CHAIN_ID || 31337),
  auction: checksum(import.meta.env.VITE_AUCTION_ADDRESS || "0x9fe46736679d2d9a65f0992f2272de9f3c7fa6e0"),
  nft: checksum(import.meta.env.VITE_NFT_ADDRESS || "0x5fbdb2315678afecb367f032d93f642f64180aa3"),
  usdc: checksum(import.meta.env.VITE_USDC_ADDRESS || "0xcf7ed3acca5a467e9e704c703e8d87f634fb0fc9"),
};

export const CHAINS = {
  31337: {
    chainId: "0x7a69",
    chainName: "Anvil",
    rpcUrls: ["http://127.0.0.1:8545"],
    nativeCurrency: { name: "Ether", symbol: "ETH", decimals: 18 },
  },
  11155111: {
    chainId: "0xaa36a7",
    chainName: "Sepolia",
    rpcUrls: ["https://rpc.sepolia.org"],
    nativeCurrency: { name: "Ether", symbol: "ETH", decimals: 18 },
    blockExplorerUrls: ["https://sepolia.etherscan.io"],
  },
};
