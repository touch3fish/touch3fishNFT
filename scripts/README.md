# 合约交互脚本使用指南

本目录对应参考项目 [lc3091/hardhatV3Nft](https://github.com/lc3091/hardhatV3Nft) 的 `scripts/interact.ethers.ts` 与 `scripts/interact.viem.ts`。Foundry 这边直接读取 `frontend/src/abi` 里的 ABI，用 Node 运行。

## 环境配置

1. 先编译合约并导出 ABI：

```bash
forge build
npm run export-abi
npm install
```

2. 配置环境变量：

```env
AUCTION_ADDRESS=0x你的代理地址
RPC_URL=http://127.0.0.1:8545
PRIVATE_KEY=0x你的私钥
```

`AUCTION_ADDRESS` 必须是代理地址，不是实现合约地址。

## 脚本说明

### Ethers.js

```bash
npm run interact:ethers
```

### Viem

```bash
npm run interact:viem
```

两个脚本都会查询：

- `getVersion`
- `auctionId`
- 拍卖 `#0` 详情
- `isEnded`
- `getPriceInDollar(address(0))`
- `tokenToOracle(address(0))`

交易示例（设置预言机、开拍、出价、结束拍卖）默认注释掉，需要时取消注释。未设置 `PRIVATE_KEY` 时只做只读查询。

## 注意

1. 不要把私钥提交到版本库
2. 开拍前卖家需要先 `approve` NFT 给拍卖代理
3. ETH 出价时 `amount` 必须等于 `msg.value`
4. USDC 出价前需要先 `approve` 拍卖代理
