import { createPublicClient, createWalletClient, formatUnits, http, zeroAddress } from "viem";
import { privateKeyToAccount } from "viem/accounts";
import { foundry } from "viem/chains";
import { envConfig, loadAbi, parseAuction } from "./lib.mjs";

const { auctionAddress, rpcUrl, privateKey } = envConfig();

async function main() {
  if (!auctionAddress) {
    throw new Error("请设置 AUCTION_ADDRESS 为拍卖代理地址");
  }

  const abi = loadAbi("touch3fishNFTAuction");
  const publicClient = createPublicClient({
    chain: foundry,
    transport: http(rpcUrl),
  });
  const account = privateKey ? privateKeyToAccount(privateKey) : null;
  const walletClient = account
    ? createWalletClient({
        account,
        chain: foundry,
        transport: http(rpcUrl),
      })
    : null;

  console.log("=== touch3fishNFTAuction 交互脚本 (Viem) ===\n");
  console.log("连接地址:", auctionAddress);
  console.log("钱包地址:", account?.address ?? "(只读)");
  console.log("网络 ID:", await publicClient.getChainId(), "\n");

  console.log("=== 查询操作 ===\n");

  const version = await publicClient.readContract({
    address: auctionAddress,
    abi,
    functionName: "getVersion",
  });
  console.log("1. 合约版本:", version);

  const auctionId = await publicClient.readContract({
    address: auctionAddress,
    abi,
    functionName: "auctionId",
  });
  console.log("2. 当前拍卖ID:", auctionId.toString());

  if (auctionId > 0n) {
    const auctionData = parseAuction(
      await publicClient.readContract({
        address: auctionAddress,
        abi,
        functionName: "auctions",
        args: [0n],
      }),
    );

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

    const ended = await publicClient.readContract({
      address: auctionAddress,
      abi,
      functionName: "isEnded",
      args: [0n],
    });
    console.log("\n4. 拍卖 #0 是否已到期:", ended);

    const ethPrice = await publicClient.readContract({
      address: auctionAddress,
      abi,
      functionName: "getPriceInDollar",
      args: [zeroAddress],
    });
    console.log("5. ETH 价格(美元):", formatUnits(ethPrice, 8));

    const oracle = await publicClient.readContract({
      address: auctionAddress,
      abi,
      functionName: "tokenToOracle",
      args: [zeroAddress],
    });
    console.log("6. ETH Oracle 地址:", oracle);
  }

  console.log("\n=== 交易操作示例 ===\n");
  console.log("注意: 以下代码展示了如何调用合约函数，实际使用时需要取消注释\n");

  // 示例 1: 设置 Oracle
  // const tx1 = await walletClient.writeContract({
  //   address: auctionAddress,
  //   abi,
  //   functionName: "setTokenOracle",
  //   args: [zeroAddress, "0x1234567890123456789012345678901234567890"],
  // });
  // await publicClient.waitForTransactionReceipt({ hash: tx1 });

  // 示例 2: 启动拍卖
  // const tx2 = await walletClient.writeContract({
  //   address: auctionAddress,
  //   abi,
  //   functionName: "start",
  //   args: [seller, 1n, nft, 1000n, 3600n, usdc],
  // });
  // await publicClient.waitForTransactionReceipt({ hash: tx2 });

  // 示例 3: ETH 出价
  // const bidAmount = 10n ** 18n;
  // const tx3 = await walletClient.writeContract({
  //   address: auctionAddress,
  //   abi,
  //   functionName: "bid",
  //   args: [0n, bidAmount],
  //   value: bidAmount,
  // });
  // await publicClient.waitForTransactionReceipt({ hash: tx3 });

  // 示例 4: 结束拍卖
  // const tx4 = await walletClient.writeContract({
  //   address: auctionAddress,
  //   abi,
  //   functionName: "end",
  //   args: [0n],
  // });
  // await publicClient.waitForTransactionReceipt({ hash: tx4 });

  console.log("=== 监听事件示例 ===\n");
  // publicClient.watchContractEvent({
  //   address: auctionAddress,
  //   abi,
  //   eventName: "Bid",
  //   onLogs: (logs) => {
  //     logs.forEach((log) => console.log("新出价:", log.args.sender, log.args.amount));
  //   },
  // });

  if (!walletClient) {
    console.log("未提供 PRIVATE_KEY，本次只执行了查询。");
  }
  console.log("脚本执行完成!");
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
