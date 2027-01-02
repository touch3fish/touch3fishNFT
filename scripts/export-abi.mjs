import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const mapping = {
  touch3fishNFTAuction: "out/touch3fishNFTAuction.sol/touch3fishNFTAuction.json",
  touch3fishNFTAuctionV2: "out/touch3fishNFTAuctionV2.sol/touch3fishNFTAuctionV2.json",
  touch3fishNFT: "out/touch3fishNFT.sol/touch3fishNFT.json",
  MockUSDC: "out/MockUSDC.sol/MockUSDC.json",
};

const outDir = resolve(root, "frontend/src/abi");
mkdirSync(outDir, { recursive: true });

for (const [name, artifactPath] of Object.entries(mapping)) {
  const artifact = JSON.parse(readFileSync(resolve(root, artifactPath), "utf8"));
  const dest = resolve(outDir, `${name}.json`);
  writeFileSync(dest, `${JSON.stringify(artifact.abi, null, 2)}\n`);
  console.log(`exported ${name} -> ${dest}`);
}
