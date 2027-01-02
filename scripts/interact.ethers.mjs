import { Contract, JsonRpcProvider, Wallet, ZeroAddress, formatEther, formatUnits } from "ethers";
import { envConfig, loadAbi, parseAuction } from "./lib.mjs";

const { auctionAddress, rpcUrl, privateKey } = envConfig();

async function main() {
  if (!auctionAddress) {
    throw new Error("请设置 AUCTION_ADDRESS 为拍卖代理地址");
  }

  const provider = new JsonRpcProvider(rpcUrl);
  const wallet = privateKey ? new Wallet(privateKey, provider) : null;
  const auction = new Contract(auctionAddress, loadAbi("touch3fishNFTAuction"), wallet ?? provider);
  const network = await provider.getNetwork();

  console.log("=== touch3fishNFTAuction 交互脚本 (Ethers.js) ===\n");
  console.log("连接地址:", auctionAddress);
  console.log("钱包地址:", wallet?.address ?? "(只读)");
  console.log("网络:", network.chainId.toString(), "\n");

  console.log("=== 查询操作 ===\n");

  const version = await auction.getVersion();
  console.log("1. 合约版本:", version);

  const auctionId = await auction.auctionId();
  console.log("2. 当前拍卖ID:", auctionId.toString());

  if (auctionId > 0n) {
    const auctionData = parseAuction(await auction.auctions(0));
    console.log("\n3. 拍卖 #0 详情:");
    console.log(" - 已结算:", auctionData.end);
    console.log(" - NFT地址:", auctionData.nft);
    console.log(" - NFT ID:", auctionData.nftId.toString());
    console.log(" - 卖家:", auctionData.seller);
    console.log(" - 开始时间:", new Date(Number(auctionData.startingTime) * 1000).toISOString());
    console.log(" - 最高出价者:", auctionData.highestBidder);
    console.log(" - 起拍价(美元):", formatUnits(auctionData.startingPriceInDollar, 8));
    console.log(" - 持续时间:", auctionData.duration.toString(), "秒");
    console.log(" - 支付代币:", auctionData.paymentToken);
    console.log(" - 最高出价:", auctionData.highestBid.toString());
    console.log(" - 最高出价(美元):", formatUnits(auctionData.highestBidInDollar, 8));
    console.log(" - 最高出价代币:", auctionData.highestBidToken);

    const ended = await auction.isEnded(0);
    console.log("\n4. 拍卖 #0 是否已到期:", ended);

    const ethPrice = await auction.getPriceInDollar(ZeroAddress);
    console.log("5. ETH 价格(美元):", formatUnits(ethPrice, 8));

    const oracle = await auction.tokenToOracle(ZeroAddress);
    console.log("6. ETH Oracle 地址:", oracle);
  }

  console.log("\n=== 交易操作示例 ===\n");
  console.log("注意: 以下代码展示了如何调用合约函数，实际使用时需要取消注释\n");

  // 示例 1: 设置 Oracle
  // const oracleAddress = "0x1234567890123456789012345678901234567890";
  // const tx1 = await auction.setTokenOracle(ZeroAddress, oracleAddress);
  // await tx1.wait();

  // 示例 2: 启动拍卖
  // const sellerAddress = "0x1234567890123456789012345678901234567890";
  // const nftAddress = "0x1234567890123456789012345678901234567890";
  // const tx2 = await auction.start(sellerAddress, 1, nftAddress, 1000, 3600, usdcAddress);
  // await tx2.wait();

  // 示例 3: ETH 出价
  // const bidAmount = ethers.parseEther("1.0");
  // const tx3 = await auction.bid(0, bidAmount, { value: bidAmount });
  // await tx3.wait();

  // 示例 4: 结束拍卖
  // const tx4 = await auction.end(0);
  // await tx4.wait();

  console.log("=== 监听事件示例 ===\n");
  // auction.on("StartBid", (id) => console.log("新拍卖启动:", id.toString()));
  // auction.on("Bid", (sender, amount) => console.log("新出价:", sender, formatEther(amount)));
  // auction.on("EndBid", (id) => console.log("拍卖结束:", id.toString()));

  console.log("脚本执行完成!");
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
