import { readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");

export function loadAbi(name) {
  return JSON.parse(readFileSync(resolve(root, `frontend/src/abi/${name}.json`), "utf8"));
}

export function envConfig() {
  return {
    auctionAddress: process.env.AUCTION_ADDRESS || "",
    rpcUrl: process.env.RPC_URL || "http://127.0.0.1:8545",
    privateKey: process.env.PRIVATE_KEY || "",
  };
}

export function parseAuction(data) {
  return {
    end: data.end ?? data[0],
    nft: data.nft ?? data[1],
    nftId: data.nftId ?? data[2],
    seller: data.seller ?? data[3],
    startingTime: data.startingTime ?? data[4],
    highestBidder: data.highestBidder ?? data[5],
    startingPriceInDollar: data.startingPriceInDollar ?? data[6],
    duration: data.duration ?? data[7],
    paymentToken: data.paymentToken ?? data[8],
    highestBid: data.highestBid ?? data[9],
    highestBidInDollar: data.highestBidInDollar ?? data[10],
    highestBidToken: data.highestBidToken ?? data[11],
  };
}
