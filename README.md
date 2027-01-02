# touch3fishNFT 拍卖市场

基于 Foundry 的 NFT 拍卖市场。业务参考 [lc3091/hardhatV3Nft](https://github.com/lc3091/hardhatV3Nft) 的 UUPS 实现，工具链改为 Foundry：`forge test`、`forge script`。

管理员开拍，用户可用 ETH 或 USDC 出价。合约通过 Chainlink 把两种资产换成美元后比较高低价。被超过的出价会立即退回。拍卖合约使用 UUPS 代理升级。

## 项目结构

```
src/touch3fishNFT.sol              ERC721，铸造 / 转移 / 销毁
src/touch3fishNFTAuction.sol       UUPS 拍卖市场 V1
src/touch3fishNFTAuctionV2.sol     升级实现
src/mocks/MockUSDC.sol             本地 6 位小数 USDC
src/mocks/MockV3Aggregator.sol     本地 Chainlink 喂价
test/                              单元、升级、集成测试
script/Deploy.s.sol                部署 NFT + 代理
script/Upgrade.s.sol               升级到 V2
scripts/interact.ethers.mjs        Ethers.js 交互脚本
scripts/interact.viem.mjs          Viem 交互脚本
frontend/                          Vite 前端
```

依赖通过 Foundry 子模块安装在 `lib/`：

```shell
forge install foundry-rs/forge-std --no-commit
forge install OpenZeppelin/openzeppelin-contracts --no-commit
forge install OpenZeppelin/openzeppelin-contracts-upgradeable --no-commit
forge install smartcontractkit/chainlink-evm --no-commit
```

- `forge-std`
- `openzeppelin-contracts` v5.7.0
- `openzeppelin-contracts-upgradeable` v5.7.0
- `chainlink-evm` v0.3.3（`AggregatorV3Interface`）

## 功能说明

### NFT

`touch3fishNFT` 部署时给部署者铸造 `tokenId = 1`。Owner 可继续 `mint` / `burn`，持有人可 `approve` 与 `transferFrom`。

### 拍卖流程

1. 卖家 `approve` NFT 给拍卖代理合约。
2. 管理员调用 `start(seller, nftId, nft, startingPriceInDollar, duration, paymentToken)`，合约托管 NFT。
3. 用户调用 `bid(auctionId, amount)`：
   - 附带 `msg.value`：ETH 出价，且 `amount` 必须等于 `msg.value`
   - 否则按 `amount` 拉取该场拍卖指定的 ERC20
4. 出价会换成 8 位小数美元，必须高于起拍价和当前最高美元价。
5. 被超过的最高出价会立即退还给上一任出价人。同一地址加价时，先退回自己上一笔，再收下新出价。
6. 到期后任何人可调用 `end(auctionId)`：
   - 有赢家：NFT 转给最高出价者，按动态手续费把成交资金分给卖家和金库
   - 无出价：NFT 退回卖家

### 价格换算

- ETH：`(amount * ethUsd) / 1e18`
- USDC：`(amount * usdcUsd) / 10 ** tokenDecimals`
- 喂价 `answer <= 0` 或超过 `maxPriceAge`（默认 1 天）会回退

Sepolia 地址：

- ETH/USD：`0x694AA1769357215DE4FAC081bf1f309aDC325306`
- USDC/USD：`0xA2F78ab2355fe2f984D808B5CeE7FD0A93D5270E`
- USDC：`0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238`

本地测试和 Anvil 部署使用 Mock 喂价与 MockUSDC。

### 动态手续费

按成交美元金额分档：

- `< 100 USD`：250 bps
- `100–1000 USD`：200 bps
- `> 1000 USD`：150 bps

Owner 可通过 `setFeeParams` / `setFeeRecipient` 调整。

### 合约升级

拍卖市场通过 `ERC1967Proxy` + UUPS 升级。Owner 调用 `upgradeToAndCall`。V2 保持 V1 存储布局，`getVersion()` 返回 `touch3fishNFTAuctionV2`，新增 `newFeature()`，并读取喂价 `decimals()`。

## 测试

```shell
forge test
forge test -vvv
```

测试使用本地 Mock 喂价，不依赖 Sepolia fork。

如需手工核对真实喂价，可自行 fork：

```shell
forge test --fork-url $SEPOLIA_RPC_URL -vvv
```

## 部署

复制环境变量：

```shell
cp .env.example .env
```

填写 `PRIVATE_KEY`、`SEPOLIA_RPC_URL`、`ETHERSCAN_API_KEY`。

本地 Anvil：

```shell
anvil
# 另一个终端
source .env
forge script script/Deploy.s.sol:Deploy --rpc-url http://127.0.0.1:8545 --broadcast
```

Sepolia：

```shell
source .env
forge script script/Deploy.s.sol:Deploy --rpc-url $SEPOLIA_RPC_URL --broadcast --verify
```

升级到 V2：

```shell
export AUCTION_PROXY=0xYourProxyAddress
forge script script/Upgrade.s.sol:Upgrade --rpc-url $SEPOLIA_RPC_URL --broadcast
```

部署脚本会打印 `touch3fishNFT`、实现合约和代理地址。交互时请使用代理地址。

## 交互脚本

对应参考项目的 Ethers.js / Viem 脚本。先编译并导出 ABI：

```shell
forge build
npm install
npm run export-abi
```

设置 `AUCTION_ADDRESS`、`RPC_URL` 后查询合约：

```shell
export AUCTION_ADDRESS=0xYourProxyAddress
export RPC_URL=http://127.0.0.1:8545
npm run interact:ethers
npm run interact:viem
```

详细说明见 [scripts/README.md](scripts/README.md)。

## 前端

```shell
cd frontend
cp .env.example .env
npm install
npm run dev
```

浏览器打开 `http://127.0.0.1:5173`。本地默认连接 Anvil，并使用 `Deploy.s.sol` 在全新 Anvil 上的确定性地址。页面支持连接钱包、查看出价、管理员开拍、ETH/USDC 出价、到期结算，以及 MockUSDC 水龙头。

如果重新部署后地址变化，把 `.env` 里的 `VITE_AUCTION_ADDRESS`、`VITE_NFT_ADDRESS`、`VITE_USDC_ADDRESS` 改成脚本打印的地址。
