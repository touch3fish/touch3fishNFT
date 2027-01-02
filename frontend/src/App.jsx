import { useCallback, useEffect, useMemo, useState } from "react";
import { formatEther, formatUnits, parseEther, parseUnits, ZeroAddress } from "ethers";
import { CHAINS, DEFAULTS } from "./lib/config.js";
import {
  auctionContract,
  nftContract,
  parseAuction,
  readProvider,
  usdcContract,
  walletProvider,
} from "./lib/contracts.js";
import { auctionStatus, formatBid, formatUsd, remainingLabel, shortAddr } from "./lib/format.js";

const emptyStart = {
  seller: "",
  nftId: "1",
  startPrice: "100",
  duration: "3600",
};

export default function App() {
  const [account, setAccount] = useState("");
  const [chainId, setChainId] = useState(DEFAULTS.chainId);
  const [status, setStatus] = useState("正在读取链上数据...");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [nowSec, setNowSec] = useState(Math.floor(Date.now() / 1000));
  const [market, setMarket] = useState({
    version: "-",
    admin: "",
    auctionCount: 0,
    ethUsd: 0n,
    usdcUsd: 0n,
    newFeature: "",
  });
  const [auctions, setAuctions] = useState([]);
  const [selectedId, setSelectedId] = useState(null);
  const [bidMode, setBidMode] = useState("eth");
  const [bidAmount, setBidAmount] = useState("0.1");
  const [startForm, setStartForm] = useState(emptyStart);
  const [mintTo, setMintTo] = useState("");
  const [mintId, setMintId] = useState("2");
  const [approveId, setApproveId] = useState("1");

  const selected = useMemo(
    () => auctions.find((item) => item.id === selectedId) ?? auctions[0] ?? null,
    [auctions, selectedId],
  );

  const isAdmin = account && market.admin && account.toLowerCase() === market.admin.toLowerCase();

  const refresh = useCallback(async () => {
    try {
      const provider = readProvider();
      const auction = auctionContract(provider);
      const [version, admin, auctionCount, ethUsd, usdcUsd] = await Promise.all([
        auction.getVersion(),
        auction.admin(),
        auction.auctionId(),
        auction.getPriceInDollar(ZeroAddress),
        auction.getPriceInDollar(DEFAULTS.usdc),
      ]);

      let newFeature = "";
      try {
        newFeature = await auction.newFeature();
      } catch {
        newFeature = "";
      }

      const next = [];
      for (let i = 0; i < Number(auctionCount); i += 1) {
        const [data, expired] = await Promise.all([auction.auctions(i), auction.isEnded(i)]);
        next.push(parseAuction(i, data, expired));
      }

      setMarket({
        version,
        admin,
        auctionCount: Number(auctionCount),
        ethUsd,
        usdcUsd,
        newFeature,
      });
      setAuctions(next);
      setSelectedId((current) => (current === null && next.length ? next[0].id : current));
      setError("");
      setStatus(`已同步 ${next.length} 场拍卖`);
    } catch (err) {
      setError(err.shortMessage || err.message || "读取合约失败，请确认 Anvil 已启动并完成部署");
      setStatus("链上读取失败");
    }
  }, []);

  useEffect(() => {
    refresh();
    const timer = setInterval(() => {
      setNowSec(Math.floor(Date.now() / 1000));
    }, 1000);
    const poll = setInterval(refresh, 8000);
    return () => {
      clearInterval(timer);
      clearInterval(poll);
    };
  }, [refresh]);

  useEffect(() => {
    if (!window.ethereum) return undefined;
    const onAccounts = (accounts) => setAccount(accounts[0] || "");
    const onChain = (hexId) => setChainId(Number(hexId));
    window.ethereum.on?.("accountsChanged", onAccounts);
    window.ethereum.on?.("chainChanged", onChain);
    return () => {
      window.ethereum.removeListener?.("accountsChanged", onAccounts);
      window.ethereum.removeListener?.("chainChanged", onChain);
    };
  }, []);

  async function connectWallet() {
    setBusy(true);
    setError("");
    try {
      const provider = await walletProvider();
      const accounts = await provider.send("eth_requestAccounts", []);
      const network = await provider.getNetwork();
      setAccount(accounts[0]);
      setChainId(Number(network.chainId));
      setMintTo(accounts[0]);
      setStartForm((form) => ({ ...form, seller: form.seller || accounts[0] }));
      if (Number(network.chainId) !== DEFAULTS.chainId) {
        await switchNetwork(DEFAULTS.chainId);
      }
    } catch (err) {
      setError(err.shortMessage || err.message);
    } finally {
      setBusy(false);
    }
  }

  async function switchNetwork(targetChainId) {
    const chain = CHAINS[targetChainId];
    if (!chain || !window.ethereum) return;
    try {
      await window.ethereum.request({
        method: "wallet_switchEthereumChain",
        params: [{ chainId: chain.chainId }],
      });
    } catch (err) {
      if (err.code === 4902) {
        await window.ethereum.request({
          method: "wallet_addEthereumChain",
          params: [chain],
        });
      } else {
        throw err;
      }
    }
  }

  async function withSigner(action) {
    setBusy(true);
    setError("");
    try {
      if (!account) {
        await connectWallet();
      }
      const provider = await walletProvider();
      const signer = await provider.getSigner();
      await action(signer);
      await refresh();
    } catch (err) {
      setError(err.shortMessage || err.reason || err.message);
    } finally {
      setBusy(false);
    }
  }

  async function handleFaucet() {
    await withSigner(async (signer) => {
      const usdc = usdcContract(signer);
      const tx = await usdc.faucet();
      setStatus("正在领取 MockUSDC...");
      await tx.wait();
      setStatus("已领取 1,000,000 USDC");
    });
  }

  async function handleMint() {
    await withSigner(async (signer) => {
      const nft = nftContract(signer);
      const tx = await nft.mint(mintTo, BigInt(mintId));
      setStatus(`正在铸造 NFT #${mintId}...`);
      await tx.wait();
      setStatus(`NFT #${mintId} 已铸造`);
    });
  }

  async function handleApproveNft() {
    await withSigner(async (signer) => {
      const nft = nftContract(signer);
      const tx = await nft.approve(DEFAULTS.auction, BigInt(approveId));
      setStatus(`正在授权 NFT #${approveId}...`);
      await tx.wait();
      setStatus(`NFT #${approveId} 已授权给拍卖合约`);
    });
  }

  async function handleStart(event) {
    event.preventDefault();
    await withSigner(async (signer) => {
      const auction = auctionContract(signer);
      const tx = await auction.start(
        startForm.seller,
        BigInt(startForm.nftId),
        DEFAULTS.nft,
        BigInt(startForm.startPrice),
        BigInt(startForm.duration),
        DEFAULTS.usdc,
      );
      setStatus("正在开启拍卖...");
      await tx.wait();
      setStatus("拍卖已开启");
    });
  }

  async function handleBid(event) {
    event.preventDefault();
    if (!selected) return;
    await withSigner(async (signer) => {
      const auction = auctionContract(signer);
      if (bidMode === "eth") {
        const amount = parseEther(bidAmount || "0");
        const tx = await auction.bid(selected.id, amount, { value: amount });
        setStatus("正在提交 ETH 出价...");
        await tx.wait();
      } else {
        const amount = parseUnits(bidAmount || "0", 6);
        const usdc = usdcContract(signer);
        const approveTx = await usdc.approve(DEFAULTS.auction, amount);
        setStatus("正在授权 USDC...");
        await approveTx.wait();
        const tx = await auction.bid(selected.id, amount);
        setStatus("正在提交 USDC 出价...");
        await tx.wait();
      }
      setStatus("出价成功");
    });
  }

  async function handleEnd() {
    if (!selected) return;
    await withSigner(async (signer) => {
      const auction = auctionContract(signer);
      const tx = await auction.end(selected.id);
      setStatus("正在结算拍卖...");
      await tx.wait();
      setStatus("拍卖已结算");
    });
  }

  return (
    <div className="page">
      <header className="topbar">
        <div>
          <p className="eyebrow">Foundry · UUPS · Chainlink</p>
          <h1>touch3fishNFT 拍卖市场</h1>
        </div>
        <div className="top-actions">
          <span className="chip">Chain {chainId}</span>
          <button className="ghost" onClick={refresh} disabled={busy}>
            刷新
          </button>
          <button onClick={connectWallet} disabled={busy}>
            {account ? shortAddr(account) : "连接钱包"}
          </button>
        </div>
      </header>

      <section className="stats">
        <article>
          <span>合约版本</span>
          <strong>{market.version}</strong>
        </article>
        <article>
          <span>ETH / USD</span>
          <strong>${formatUsd(market.ethUsd)}</strong>
        </article>
        <article>
          <span>USDC / USD</span>
          <strong>${formatUsd(market.usdcUsd)}</strong>
        </article>
        <article>
          <span>拍卖数量</span>
          <strong>{market.auctionCount}</strong>
        </article>
      </section>

      {market.newFeature ? <p className="banner">{market.newFeature}</p> : null}
      <p className="status-line">{status}</p>
      {error ? <p className="error">{error}</p> : null}

      <main className="layout">
        <section className="panel">
          <div className="panel-head">
            <h2>拍卖列表</h2>
            <span>{auctions.length} 场</span>
          </div>
          {auctions.length === 0 ? (
            <p className="empty">还没有拍卖。管理员授权 NFT 后即可开拍。</p>
          ) : (
            <div className="cards">
              {auctions.map((item) => (
                <button
                  key={item.id}
                  className={`card ${selected?.id === item.id ? "active" : ""}`}
                  onClick={() => setSelectedId(item.id)}
                >
                  <div className="card-top">
                    <strong>拍卖 #{item.id}</strong>
                    <em>{auctionStatus(item, item.expired)}</em>
                  </div>
                  <p>NFT #{item.nftId.toString()}</p>
                  <p>{formatBid(item.highestBid, item.highestBidToken)}</p>
                  <p>${formatUsd(item.highestBidInDollar || item.startingPriceInDollar)}</p>
                  <p>{remainingLabel(item.startingTime, item.duration, nowSec)}</p>
                </button>
              ))}
            </div>
          )}
        </section>

        <section className="panel detail">
          <div className="panel-head">
            <h2>{selected ? `拍卖 #${selected.id}` : "拍卖详情"}</h2>
            {selected ? <span>{auctionStatus(selected, selected.expired)}</span> : null}
          </div>
          {selected ? (
            <>
              <dl>
                <div>
                  <dt>卖家</dt>
                  <dd>{shortAddr(selected.seller)}</dd>
                </div>
                <div>
                  <dt>NFT</dt>
                  <dd>
                    {shortAddr(selected.nft)} #{selected.nftId.toString()}
                  </dd>
                </div>
                <div>
                  <dt>起拍价</dt>
                  <dd>${formatUsd(selected.startingPriceInDollar)}</dd>
                </div>
                <div>
                  <dt>最高出价</dt>
                  <dd>
                    {formatBid(selected.highestBid, selected.highestBidToken)} · $
                    {formatUsd(selected.highestBidInDollar)}
                  </dd>
                </div>
                <div>
                  <dt>最高出价人</dt>
                  <dd>{selected.highestBidder === ZeroAddress ? "暂无" : shortAddr(selected.highestBidder)}</dd>
                </div>
                <div>
                  <dt>剩余时间</dt>
                  <dd>{remainingLabel(selected.startingTime, selected.duration, nowSec)}</dd>
                </div>
              </dl>

              {!selected.end && !selected.expired ? (
                <form className="stack" onSubmit={handleBid}>
                  <div className="row">
                    <label>
                      <input
                        type="radio"
                        name="bidMode"
                        checked={bidMode === "eth"}
                        onChange={() => {
                          setBidMode("eth");
                          setBidAmount("0.1");
                        }}
                      />
                      ETH
                    </label>
                    <label>
                      <input
                        type="radio"
                        name="bidMode"
                        checked={bidMode === "usdc"}
                        onChange={() => {
                          setBidMode("usdc");
                          setBidAmount("200");
                        }}
                      />
                      USDC
                    </label>
                  </div>
                  <input
                    value={bidAmount}
                    onChange={(event) => setBidAmount(event.target.value)}
                    placeholder={bidMode === "eth" ? "ETH 数量" : "USDC 数量"}
                  />
                  <button type="submit" disabled={busy}>
                    出价
                  </button>
                </form>
              ) : null}

              {!selected.end && selected.expired ? (
                <button onClick={handleEnd} disabled={busy}>
                  结算拍卖
                </button>
              ) : null}
            </>
          ) : (
            <p className="empty">选择一场拍卖查看出价和结算操作。</p>
          )}
        </section>
      </main>

      <section className="panel actions">
        <div className="panel-head">
          <h2>操作台</h2>
          <span>{isAdmin ? "当前是管理员" : "连接管理员钱包后可开拍"}</span>
        </div>
        <div className="action-grid">
          <form
            className="stack"
            onSubmit={(event) => {
              event.preventDefault();
              handleMint();
            }}
          >
            <h3>铸造 NFT</h3>
            <input value={mintTo} onChange={(event) => setMintTo(event.target.value)} placeholder="接收地址" />
            <input value={mintId} onChange={(event) => setMintId(event.target.value)} placeholder="tokenId" />
            <button type="submit" disabled={busy}>
              铸造
            </button>
          </form>

          <form
            className="stack"
            onSubmit={(event) => {
              event.preventDefault();
              handleApproveNft();
            }}
          >
            <h3>授权 NFT</h3>
            <input value={approveId} onChange={(event) => setApproveId(event.target.value)} placeholder="tokenId" />
            <button type="submit" disabled={busy}>
              Approve 给拍卖合约
            </button>
          </form>

          <form className="stack" onSubmit={handleStart}>
            <h3>管理员开拍</h3>
            <input
              value={startForm.seller}
              onChange={(event) => setStartForm({ ...startForm, seller: event.target.value })}
              placeholder="卖家地址"
            />
            <input
              value={startForm.nftId}
              onChange={(event) => setStartForm({ ...startForm, nftId: event.target.value })}
              placeholder="NFT ID"
            />
            <input
              value={startForm.startPrice}
              onChange={(event) => setStartForm({ ...startForm, startPrice: event.target.value })}
              placeholder="起拍价 USD"
            />
            <input
              value={startForm.duration}
              onChange={(event) => setStartForm({ ...startForm, duration: event.target.value })}
              placeholder="持续秒数"
            />
            <button type="submit" disabled={busy}>
              开启拍卖
            </button>
          </form>

          <div className="stack">
            <h3>本地水龙头</h3>
            <p>Anvil 部署的 MockUSDC 可直接领取测试币，再用于 USDC 出价。</p>
            <button onClick={handleFaucet} disabled={busy}>
              领取 MockUSDC
            </button>
            <p className="hint">ETH 余额单位示例：{formatEther(parseEther("1"))} ETH</p>
            <p className="hint">USDC 精度：{formatUnits(parseUnits("1", 6), 6)}</p>
          </div>
        </div>
      </section>
    </div>
  );
}
