import { formatEther, formatUnits, ZeroAddress } from "ethers";

export function shortAddr(value) {
  if (!value) return "-";
  return `${value.slice(0, 6)}...${value.slice(-4)}`;
}

export function formatUsd(value) {
  return Number(formatUnits(value ?? 0n, 8)).toLocaleString("zh-CN", {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  });
}

export function formatBid(amount, token) {
  if (!amount) return "暂无出价";
  if (!token || token === ZeroAddress) {
    return `${formatEther(amount)} ETH`;
  }
  return `${formatUnits(amount, 6)} USDC`;
}

export function remainingLabel(startingTime, duration, nowSec) {
  const end = Number(startingTime) + Number(duration);
  const left = end - nowSec;
  if (left <= 0) return "已到期";
  const h = Math.floor(left / 3600);
  const m = Math.floor((left % 3600) / 60);
  const s = left % 60;
  if (h > 0) return `${h}小时 ${m}分 ${s}秒`;
  if (m > 0) return `${m}分 ${s}秒`;
  return `${s}秒`;
}

export function auctionStatus(auction, expired) {
  if (auction.end) return "已结算";
  if (expired) return "待结算";
  return "进行中";
}
