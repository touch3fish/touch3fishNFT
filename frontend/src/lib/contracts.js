import { Contract, JsonRpcProvider, BrowserProvider } from "ethers";
import auctionAbi from "../abi/touch3fishNFTAuction.json";
import auctionV2Abi from "../abi/touch3fishNFTAuctionV2.json";
import nftAbi from "../abi/touch3fishNFT.json";
import usdcAbi from "../abi/MockUSDC.json";
import { DEFAULTS } from "./config.js";

export function readProvider(rpcUrl = DEFAULTS.rpcUrl) {
  return new JsonRpcProvider(rpcUrl);
}

export async function walletProvider() {
  if (!window.ethereum) {
    throw new Error("未检测到 MetaMask，请先安装浏览器钱包");
  }
  return new BrowserProvider(window.ethereum);
}

export function auctionContract(runner, address = DEFAULTS.auction) {
  return new Contract(address, auctionV2Abi.length >= auctionAbi.length ? auctionV2Abi : auctionAbi, runner);
}

export function nftContract(runner, address = DEFAULTS.nft) {
  return new Contract(address, nftAbi, runner);
}

export function usdcContract(runner, address = DEFAULTS.usdc) {
  return new Contract(address, usdcAbi, runner);
}

export function parseAuction(id, data, expired) {
  return {
    id,
    end: data.end,
    nft: data.nft,
    nftId: data.nftId,
    seller: data.seller,
    startingTime: data.startingTime,
    highestBidder: data.highestBidder,
    startingPriceInDollar: data.startingPriceInDollar,
    duration: data.duration,
    paymentToken: data.paymentToken,
    highestBid: data.highestBid,
    highestBidInDollar: data.highestBidInDollar,
    highestBidToken: data.highestBidToken,
    expired,
  };
}
