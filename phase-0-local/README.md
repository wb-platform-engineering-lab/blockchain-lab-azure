# Phase 0 — Local Besu Network

> **Azure services introduced:** None — local Docker only | **Cost:** $0

---

## Business context

Before spending a cent on Azure, the engineering team needs to prove the concept works. The board has approved the FreshTrack project — but only if a working prototype is demonstrated in a conference room by Friday. No cloud account, no Kubernetes cluster, no smart contracts yet. Just: *does a shared, tamper-proof ledger actually work?*

The engineering team spins up a 4-node private Ethereum network on a laptop, deploys the first smart contract, and demonstrates end-to-end traceability. The demo takes 20 minutes. The board approves the cloud budget.

## What you will build

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        FreshTrack Local Network                              │
│                                                                              │
│   ┌──────────────────┐    ┌──────────────────┐                              │
│   │   Node 1         │    │   Node 2         │                              │
│   │   FreshTrack     │◄──►│   SuperCo Retail │                              │
│   │   (bootnode)     │    │                  │                              │
│   │   :8545 RPC      │    │   :8547 RPC      │                              │
│   │   :9545 metrics  │    │   :9546 metrics  │                              │
│   └────────┬─────────┘    └────────┬─────────┘                              │
│            │                       │                                         │
│            │    QBFT Consensus     │                                         │
│            │   (2s block time)     │                                         │
│            │                       │                                         │
│   ┌────────┴─────────┐    ┌────────┴─────────┐                              │
│   │   Node 3         │◄──►│   Node 4         │                              │
│   │  ColdChain       │    │  FreshTrack      │                              │
│   │  Logistics       │    │  Secondary       │                              │
│   │   :8548 RPC      │    │   :8549 RPC      │                              │
│   │   :9547 metrics  │    │   :9548 metrics  │                              │
│   └──────────────────┘    └──────────────────┘                              │
│                                                                              │
│   ┌──────────────────────────────────────────┐                              │
│   │         Block Explorer (Sirato)          │                              │
│   │              :25000                      │                              │
│   └──────────────────────────────────────────┘                              │
│                                                                              │
│   ┌──────────────────────────────────────────┐                              │
│   │           Smart Contracts                │                              │
│   │   ProductLot.sol  ·  TraceEvent.sol      │                              │
│   └──────────────────────────────────────────┘                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

**QBFT consensus requires a minimum of 4 validators.** The network can tolerate 1 faulty node (`⌊(4−1)/3⌋ = 1`). If 2 or more nodes go down, block production stops until they recover.

---

## Blockchain concepts introduced

| Concept | What it means in FreshTrack |
|---|---|
| **QBFT** | Quorum Byzantine Fault Tolerant consensus — validators take turns proposing blocks, ⅔ must agree before a block is committed |
| **Validator** | A node that participates in consensus — in production, each consortium organisation runs one |
| **Genesis block** | Block 0 — defines the initial state of the chain, the validator set, and the chain rules |
| **enode** | A node's network identity — public key + IP + port — used for peer discovery |
| **Wallet** | An Ethereum account — a private key that signs transactions, proving who sent them |
| **Smart contract** | Code deployed on-chain that enforces rules — `ProductLot.sol` prevents non-owners from modifying a lot |
| **Transaction** | Any state change on the chain — registering a lot, transferring custody, issuing a recall |
| **Event** | A log emitted when something happens on-chain — your API listens for `RecallIssued` to trigger alerts |
| **ABI** | Application Binary Interface — the schema that describes a contract's functions, used by ethers.js to call them |
| **Finality** | In QBFT, once a block is committed, it cannot be reversed — unlike public Ethereum which has probabilistic finality |

---

## Prerequisites

```bash
# Verify Docker is running
docker --version       # 24.x or later
docker compose version # 2.x or later

# Node.js for Hardhat (Challenges 5–9)
node --version         # 20.x or later
npm --version          # 10.x or later
```

---

## Challenge 1 — Bootstrap the network configuration

**Goal:** Generate 4 validator node keys and a genesis block. Understand what each file does and why it cannot be regenerated after the network starts.

### Step 1: Run the generator

```bash
cd phase-0-local
bash generate.sh
```

Expected output:

```
Generating QBFT network configuration...

Generated files:
phase-0-local/networkFiles/genesis.json
phase-0-local/networkFiles/keys/0x7dbd.../key
phase-0-local/networkFiles/keys/0x7dbd.../key.pub
phase-0-local/networkFiles/keys/0xcea1.../key
phase-0-local/networkFiles/keys/0xcea1.../key.pub
phase-0-local/networkFiles/keys/0xe88a.../key
phase-0-local/networkFiles/keys/0xe88a.../key.pub
phase-0-local/networkFiles/keys/0xefd4.../key
phase-0-local/networkFiles/keys/0xefd4.../key.pub

Done. Run: docker-compose up -d
```

### Step 2: Inspect the genesis block

```bash
cat networkFiles/genesis.json | jq .config
```

Key fields to understand:

```json
{
  "chainId": 1337,
  "qbft": {
    "blockperiodseconds": 2,
    "epochlength": 30000,
    "requesttimeoutseconds": 4
  }
}
```

- `chainId: 1337` — the network ID, used by wallets and tools to identify this chain. Never reuse mainnet chain IDs (1 = Ethereum mainnet).
- `blockperiodseconds: 2` — a new block is produced every 2 seconds regardless of transaction volume.
- `requesttimeoutseconds: 4` — if the current block proposer does not respond within 4 seconds, validators elect a new one.

### Step 3: Understand the extraData field

```bash
cat networkFiles/genesis.json | jq .extraData
```

The `extraData` field is an RLP-encoded list of the 4 validator addresses. This is how the network knows who the initial validators are without any on-chain transaction. It is baked into block 0.

> **Why this matters:** If you lose the node keys and regenerate them, the new validator addresses will not match the ones in `extraData`. The network will refuse to start. The keys and genesis file are inseparable.

---

## Challenge 2 — Start the network

**Goal:** Start all 4 nodes and the block explorer. Verify the nodes peer with each other and begin producing blocks.

### Step 1: Copy the example env file

The `docker-compose.yml` expects a `.env` file with the Node 1 enode. Extract it:

```bash
NODE1_PUBKEY=$(cat networkFiles/keys/$(ls networkFiles/keys/ | head -1)/key.pub)
echo "NODE1_ENODE=${NODE1_PUBKEY}" > .env
cat .env
```

### Step 2: Start the stack

```bash
docker compose up -d
```

Expected:

```
[+] Running 6/6
 ✔ Network phase-0-local_freshtrack   Created
 ✔ Container freshtrack-node-1        Started
 ✔ Container freshtrack-node-2        Started
 ✔ Container freshtrack-node-3        Started
 ✔ Container freshtrack-node-4        Started
 ✔ Container freshtrack-explorer      Started
```

### Step 3: Watch the logs

```bash
docker compose logs -f node-1
```

Look for these lines — they confirm the node is peering and producing blocks:

```
INFO  | Adding peer: enode://...
INFO  | Imported #1 / 0 tx / ...
INFO  | Imported #2 / 0 tx / ...
```

Hit `Ctrl+C` to stop following logs.

### Step 4: Verify all 4 nodes are running

```bash
docker compose ps
```

Expected — all containers should show `running`:

```
NAME                   IMAGE                    STATUS
freshtrack-explorer    consensys/quorum-...     running
freshtrack-node-1      hyperledger/besu:latest  running
freshtrack-node-2      hyperledger/besu:latest  running
freshtrack-node-3      hyperledger/besu:latest  running
freshtrack-node-4      hyperledger/besu:latest  running
```

---

## Challenge 3 — Open the block explorer

**Goal:** Confirm blocks are being produced and all 4 validators are visible.

### Step 1: Open the explorer

Navigate to `http://localhost:25000` in your browser.

You should see:
- **Block height** incrementing every 2 seconds
- **4 validators** listed in the network view
- **0 transactions** — the network is producing empty blocks (normal)

### Step 2: Watch a block be produced

Click on the latest block number. You will see:

```
Block #42
Timestamp: 2026-04-21T...
Validator: 0x7dbd...
Transactions: 0
Gas used: 0
```

The `Validator` field shows which node proposed this block. QBFT validators rotate in a round-robin order — block 1 is proposed by validator 1, block 2 by validator 2, and so on.

---

## Challenge 4 — Query the RPC endpoint

**Goal:** Use `curl` to call the Ethereum JSON-RPC API directly. Understand the raw protocol that ethers.js wraps.

### Step 1: Get the current block number

```bash
curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' | jq
```

Expected:

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "result": "0x2a"
}
```

Convert the hex result to decimal:

```bash
echo $((16#2a))   # → 42
```

### Step 2: Get the validator set

```bash
curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"qbft_getValidatorsByBlockNumber","params":["latest"],"id":1}' | jq
```

Expected — 4 validator addresses:

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "result": [
    "0x7dbd425f50e6aecd5fb13a0595cb981a5654fbe8",
    "0xcea1cf6b396afeb98c20f4cc690b86338aedd190",
    "0xe88aa3a9cf213234a2d705d84542d530848b7277",
    "0xefd47a95ef0fb451f9fc766189c96ead1d10955d"
  ]
}
```

### Step 3: Get peer count

```bash
curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"net_peerCount","params":[],"id":1}' | jq -r '.result' | xargs printf '%d\n'
```

Expected: `3` (node-1 is connected to nodes 2, 3, and 4).

### Step 4: Poll the block number twice

```bash
BLOCK1=$(curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' | jq -r '.result')

sleep 6

BLOCK2=$(curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' | jq -r '.result')

echo "Block before: $((16#${BLOCK1#0x}))"
echo "Block after:  $((16#${BLOCK2#0x}))"
echo "Blocks produced in 6 seconds: $(( $((16#${BLOCK2#0x})) - $((16#${BLOCK1#0x})) ))"
```

Expected: `3` blocks produced (one every 2 seconds).

---

## Challenge 5 — Compile the first smart contract

**Goal:** Set up a Hardhat project, write `ProductLot.sol`, and compile it. Understand what the ABI and bytecode are used for.

### Step 1: Create the Hardhat project

```bash
mkdir -p phase-0-local/contracts && cd phase-0-local/contracts
npm init -y
npm install --save-dev hardhat @nomicfoundation/hardhat-toolbox
npx hardhat init
# Select: Create a JavaScript project
# Accept all defaults
```

### Step 2: Write `ProductLot.sol`

Create `contracts/ProductLot.sol`:

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * ProductLot — FreshTrack Phase 0
 *
 * Records agricultural product lots on-chain.
 * Only the address that registered a lot can transfer it.
 * Once a recall is issued, it cannot be reversed.
 *
 * INTENTIONAL SIMPLICITY: This contract uses a simple owner check
 * instead of a full role system. Phase 3 adds AccessControl.
 */
contract ProductLot {

    struct Lot {
        string  id;           // e.g. "LOT-2026-001"
        string  cropType;     // e.g. "Romaine Lettuce"
        address currentOwner; // who holds custody right now
        address origin;       // farm that created the lot
        uint256 harvestDate;  // Unix timestamp
        bool    recalled;
    }

    // lotId → Lot
    mapping(string => Lot) private lots;

    // ── Events ───────────────────────────────────────────────────────────────

    event LotRegistered(
        string  indexed lotId,
        string          cropType,
        address indexed farm,
        uint256         harvestDate
    );

    event CustodyTransferred(
        string  indexed lotId,
        address indexed from,
        address indexed to,
        uint256         timestamp
    );

    event RecallIssued(
        string  indexed lotId,
        address indexed issuedBy,
        uint256         timestamp
    );

    // ── Write functions ───────────────────────────────────────────────────────

    /**
     * Register a new product lot.
     * The caller becomes the first custodian (origin farm).
     */
    function register(
        string  calldata lotId,
        string  calldata cropType,
        uint256          harvestDate
    ) external {
        require(bytes(lots[lotId].id).length == 0, "Lot already exists");
        require(bytes(lotId).length > 0,           "lotId cannot be empty");

        lots[lotId] = Lot({
            id:           lotId,
            cropType:     cropType,
            currentOwner: msg.sender,
            origin:       msg.sender,
            harvestDate:  harvestDate,
            recalled:     false
        });

        emit LotRegistered(lotId, cropType, msg.sender, harvestDate);
    }

    /**
     * Transfer custody to another address.
     * Only the current custodian can call this.
     */
    function transfer(string calldata lotId, address to) external {
        Lot storage lot = lots[lotId];
        require(bytes(lot.id).length > 0,  "Lot does not exist");
        require(lot.currentOwner == msg.sender, "Not the current custodian");
        require(!lot.recalled,                  "Lot has been recalled");
        require(to != address(0),               "Invalid recipient");

        address from = lot.currentOwner;
        lot.currentOwner = to;

        emit CustodyTransferred(lotId, from, to, block.timestamp);
    }

    /**
     * Issue a recall. Immutable once set.
     */
    function recall(string calldata lotId) external {
        Lot storage lot = lots[lotId];
        require(bytes(lot.id).length > 0, "Lot does not exist");
        require(!lot.recalled,            "Already recalled");

        lot.recalled = true;

        emit RecallIssued(lotId, msg.sender, block.timestamp);
    }

    // ── Read functions ────────────────────────────────────────────────────────

    function getLot(string calldata lotId) external view returns (Lot memory) {
        require(bytes(lots[lotId].id).length > 0, "Lot does not exist");
        return lots[lotId];
    }

    function isRecalled(string calldata lotId) external view returns (bool) {
        return lots[lotId].recalled;
    }
}
```

### Step 3: Configure Hardhat for the local network

Update `hardhat.config.js`:

```javascript
require("@nomicfoundation/hardhat-toolbox");

module.exports = {
  solidity: "0.8.20",
  networks: {
    local: {
      url: "http://localhost:8545",
      chainId: 1337,
      // Pre-funded account from genesis.json alloc
      accounts: ["0x8f2a55949038a9610f50fb23b5883af3b4ecb3c3a3a50b056f3f0b9d4b9d8c7e"],
    },
  },
};
```

### Step 4: Compile

```bash
npx hardhat compile
```

Expected:

```
Compiled 1 Solidity file successfully (evm target: paris).
```

Inspect the output:

```bash
ls artifacts/contracts/ProductLot.sol/
# ProductLot.json  ProductLot.dbg.json

cat artifacts/contracts/ProductLot.sol/ProductLot.json | jq '.abi | length'
# Number of ABI entries (functions + events)

cat artifacts/contracts/ProductLot.sol/ProductLot.json | jq '.bytecode' | wc -c
# Bytecode size in hex chars — this is what gets deployed on-chain
```

> **What is the ABI?** The ABI (Application Binary Interface) is a JSON array that describes every function and event in the contract — their names, parameter types, and return types. ethers.js uses the ABI to encode function calls into the binary format the EVM expects. Without the ABI, you cannot call a deployed contract.

---

## Challenge 6 — Deploy the contract on-chain

**Goal:** Write a deploy script and deploy `ProductLot` to the running local network. Record the deployed address.

### Step 1: Write the deploy script

Create `scripts/deploy.js`:

```javascript
const { ethers } = require("hardhat");
const fs = require("fs");
const path = require("path");

async function main() {
  const [deployer] = await ethers.getSigners();

  console.log("Deploying contracts with:", deployer.address);

  const balance = await ethers.provider.getBalance(deployer.address);
  console.log("Account balance:", ethers.formatEther(balance), "ETH");

  // Deploy ProductLot
  const ProductLot = await ethers.getContractFactory("ProductLot");
  const productLot = await ProductLot.deploy();
  await productLot.waitForDeployment();

  const address = await productLot.getAddress();
  const txHash  = productLot.deploymentTransaction().hash;
  const block   = await ethers.provider.getBlockNumber();

  console.log("\nProductLot deployed:");
  console.log("  Address:    ", address);
  console.log("  Tx hash:    ", txHash);
  console.log("  Block:      ", block);

  // Save deployment info for Phase 4 (API)
  const deploymentsDir = path.join(__dirname, "../deployments");
  fs.mkdirSync(deploymentsDir, { recursive: true });

  const deployment = {
    network:     "local",
    chainId:     1337,
    deployedAt:  new Date().toISOString(),
    block,
    contracts: {
      ProductLot: {
        address,
        txHash,
      },
    },
  };

  fs.writeFileSync(
    path.join(deploymentsDir, "local.json"),
    JSON.stringify(deployment, null, 2)
  );

  console.log("\nDeployment saved to deployments/local.json");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
```

### Step 2: Deploy

```bash
npx hardhat run scripts/deploy.js --network local
```

Expected:

```
Deploying contracts with: 0xfe3b557e8fb62b89f4916b721be55ceb828dbd73
Account balance: 200.0 ETH

ProductLot deployed:
  Address:     0x42699A7612A82f1d9C36148af9C77354759b210a
  Tx hash:     0xabc123...
  Block:       47

Deployment saved to deployments/local.json
```

### Step 3: Verify on the block explorer

Open `http://localhost:25000` and navigate to the transaction hash. You should see:

```
Transaction type: Contract creation
From: 0xfe3b...
To: (contract creation)
Contract address: 0x4269...
Status: Success
```

---

## Challenge 7 — Register a product lot

**Goal:** Call `ProductLot.register()` from a Node.js script using ethers.js. Record the transaction hash and event log.

### Step 1: Write the interaction script

Create `scripts/register-lot.js`:

```javascript
const { ethers } = require("hardhat");
const deployment = require("../deployments/local.json");

async function main() {
  const [farm] = await ethers.getSigners();

  const ProductLot = await ethers.getContractFactory("ProductLot");
  const contract = ProductLot.attach(deployment.contracts.ProductLot.address);

  const lotId      = "LOT-2026-001";
  const cropType   = "Romaine Lettuce";
  const harvestDate = Math.floor(Date.now() / 1000);

  console.log("Registering lot:", lotId);
  console.log("Farm address:   ", farm.address);

  const tx = await contract.register(lotId, cropType, harvestDate);
  console.log("Transaction hash:", tx.hash);

  const receipt = await tx.wait();
  console.log("Confirmed in block:", receipt.blockNumber);
  console.log("Gas used:          ", receipt.gasUsed.toString());

  // Decode the LotRegistered event
  const event = receipt.logs
    .map(log => { try { return contract.interface.parseLog(log); } catch { return null; } })
    .find(e => e?.name === "LotRegistered");

  if (event) {
    console.log("\nEvent: LotRegistered");
    console.log("  lotId:      ", event.args.lotId);
    console.log("  cropType:   ", event.args.cropType);
    console.log("  farm:       ", event.args.farm);
    console.log("  harvestDate:", new Date(Number(event.args.harvestDate) * 1000).toISOString());
  }

  // Read back from chain
  const lot = await contract.getLot(lotId);
  console.log("\nOn-chain state:");
  console.log("  id:          ", lot.id);
  console.log("  cropType:    ", lot.cropType);
  console.log("  currentOwner:", lot.currentOwner);
  console.log("  origin:      ", lot.origin);
  console.log("  recalled:    ", lot.recalled);
}

main().catch(console.error);
```

```bash
npx hardhat run scripts/register-lot.js --network local
```

Expected:

```
Registering lot: LOT-2026-001
Farm address:    0xfe3b557e8fb62b89f4916b721be55ceb828dbd73
Transaction hash: 0xdef456...
Confirmed in block: 52
Gas used:          89423

Event: LotRegistered
  lotId:       LOT-2026-001
  cropType:    Romaine Lettuce
  farm:        0xfe3b557e8fb62b89f4916b721be55ceb828dbd73
  harvestDate: 2026-04-21T...

On-chain state:
  id:           LOT-2026-001
  cropType:     Romaine Lettuce
  currentOwner: 0xfe3b557e8fb62b89f4916b721be55ceb828dbd73
  origin:       0xfe3b557e8fb62b89f4916b721be55ceb828dbd73
  recalled:     false
```

---

## Challenge 8 — Record a custody transfer

**Goal:** Transfer the lot from the farm to a logistics company. Verify the full provenance chain by querying all `CustodyTransferred` events.

### Step 1: Write the transfer script

Create `scripts/transfer-lot.js`:

```javascript
const { ethers } = require("hardhat");
const deployment = require("../deployments/local.json");

// Second pre-funded account — ColdChain Logistics
const COLDCHAIN_ADDRESS = "0x627306090abaB3A6e1400e9345bC60c78a8BEf57";
const SUPERCO_ADDRESS   = "0xf17f52151EbEF6C7334FAD080c5704D77216b732";

async function main() {
  const [farm] = await ethers.getSigners();

  const ProductLot = await ethers.getContractFactory("ProductLot");
  const contract = ProductLot.attach(deployment.contracts.ProductLot.address);

  const lotId = "LOT-2026-001";

  // Transfer 1: Farm → ColdChain Logistics
  console.log("Transfer 1: Farm → ColdChain Logistics");
  const tx1 = await contract.connect(farm).transfer(lotId, COLDCHAIN_ADDRESS);
  const r1  = await tx1.wait();
  console.log("  tx:", tx1.hash, "| block:", r1.blockNumber);

  // Transfer 2: ColdChain → SuperCo Retail
  // Note: we are simulating ColdChain's wallet with a different signer
  const provider  = ethers.provider;
  const coldchain = new ethers.Wallet(
    "0xae6ae8e5ccbfb04590405997ee2d52d2b330726137b875053c36d94e974d162f",
    provider
  );
  console.log("\nTransfer 2: ColdChain Logistics → SuperCo Retail");
  const tx2 = await contract.connect(coldchain).transfer(lotId, SUPERCO_ADDRESS);
  const r2  = await tx2.wait();
  console.log("  tx:", tx2.hash, "| block:", r2.blockNumber);

  // Query the full provenance chain from events
  console.log("\n── Full provenance chain for", lotId, "──");

  const filter = contract.filters.CustodyTransferred(lotId);
  const events = await contract.queryFilter(filter, 0, "latest");

  events.forEach((e, i) => {
    console.log(`\nCustody transfer #${i + 1}:`);
    console.log("  From:      ", e.args.from);
    console.log("  To:        ", e.args.to);
    console.log("  Timestamp: ", new Date(Number(e.args.timestamp) * 1000).toISOString());
    console.log("  Block:     ", e.blockNumber);
    console.log("  Tx:        ", e.transactionHash);
  });

  const lot = await contract.getLot(lotId);
  console.log("\nCurrent custodian:", lot.currentOwner);
}

main().catch(console.error);
```

```bash
npx hardhat run scripts/transfer-lot.js --network local
```

Expected:

```
Transfer 1: Farm → ColdChain Logistics
  tx: 0x111... | block: 55
Transfer 2: ColdChain Logistics → SuperCo Retail
  tx: 0x222... | block: 57

── Full provenance chain for LOT-2026-001 ──

Custody transfer #1:
  From:       0xfe3b... (farm)
  To:         0x6273... (ColdChain)
  Timestamp:  2026-04-21T...
  Block:      55
  Tx:         0x111...

Custody transfer #2:
  From:       0x6273... (ColdChain)
  To:         0xf17f... (SuperCo)
  Timestamp:  2026-04-21T...
  Block:      57
  Tx:         0x222...

Current custodian: 0xf17f...
```

This is the traceability demo. Given lot `LOT-2026-001`, you can reconstruct exactly where it has been and when — directly from the chain, without trusting any intermediary.

---

## Challenge 9 — Verify immutability

**Goal:** Attempt to transfer a lot from the wrong wallet. Confirm the transaction reverts. Understand why this is the core value proposition of smart contracts.

### Step 1: Attempt an unauthorised transfer

```javascript
// scripts/verify-immutability.js
const { ethers } = require("hardhat");
const deployment = require("../deployments/local.json");

async function main() {
  const [farm] = await ethers.getSigners();

  const ProductLot = await ethers.getContractFactory("ProductLot");
  const contract   = ProductLot.attach(deployment.contracts.ProductLot.address);

  const lotId = "LOT-2026-001";

  console.log("Attempting transfer from farm wallet...");
  console.log("(The farm is no longer the custodian — SuperCo holds it)");

  try {
    const tx = await contract.connect(farm).transfer(
      lotId,
      "0x0000000000000000000000000000000000000001"
    );
    await tx.wait();
    console.log("ERROR: transfer succeeded — this should not happen!");
  } catch (err) {
    console.log("\nTransaction reverted as expected.");
    console.log("Revert reason:", err.message.match(/reason="([^"]+)"/)?.[1] ?? err.shortMessage);
  }

  // Confirm the custodian did not change
  const lot = await contract.getLot(lotId);
  console.log("\nCustodian unchanged:", lot.currentOwner);
  console.log("(Still SuperCo Retail — the revert rolled back all state changes)");
}

main().catch(console.error);
```

```bash
npx hardhat run scripts/verify-immutability.js --network local
```

Expected:

```
Attempting transfer from farm wallet...
(The farm is no longer the custodian — SuperCo holds it)

Transaction reverted as expected.
Revert reason: Not the current custodian

Custodian unchanged: 0xf17f52151EbEF6C7334FAD080c5704D77216b732
(Still SuperCo Retail — the revert rolled back all state changes)
```

> **Why this matters:** No backend developer, database administrator, or cloud provider can override this. The rule — *only the current custodian can transfer* — is executed by every node on the network simultaneously. There is no single point of failure and no single point of trust. This is what the board funded.

---

## Challenge 10 — Simulate a node failure and verify fault tolerance

**Goal:** Stop one validator node and confirm the network continues producing blocks. Observe how QBFT handles the failure. Shut down cleanly.

### Step 1: Kill one validator

```bash
docker compose stop node-3
```

### Step 2: Verify blocks continue

```bash
BLOCK1=$(curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' | jq -r '.result')

sleep 10

BLOCK2=$(curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' | jq -r '.result')

echo "Blocks produced with 3/4 validators: $(( $((16#${BLOCK2#0x})) - $((16#${BLOCK1#0x})) ))"
```

Expected: `~5` blocks produced. The network continues because QBFT requires only ⌈(2/3)⌉ of validators = 3 out of 4 to agree.

### Step 3: Kill a second node — network should stall

```bash
docker compose stop node-4
```

```bash
BLOCK1=$(curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' | jq -r '.result')

sleep 10

BLOCK2=$(curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' | jq -r '.result')

echo "Blocks produced with 2/4 validators: $(( $((16#${BLOCK2#0x})) - $((16#${BLOCK1#0x})) ))"
```

Expected: `0`. Block production stops — 2 out of 4 validators cannot form a ⅔ quorum.

### Step 4: Restore and verify recovery

```bash
docker compose start node-3 node-4

sleep 6

BLOCK=$(curl -s -X POST http://localhost:8545 \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_blockNumber","params":[],"id":1}' | jq -r '.result')

echo "Network resumed at block: $((16#${BLOCK#0x}))"
```

### Step 5: Shut down cleanly

```bash
docker compose down -v
```

The `-v` flag removes the data volumes. Every time you run `docker compose up` after a clean shutdown, you start from block 0 — the chain has no memory between runs (unless you remove `-v`).

---

## Architecture summary

```
What you proved in Phase 0:

✓ A 4-node private Ethereum network runs locally in under 2 minutes
✓ Blocks are produced every 2 seconds with QBFT consensus
✓ Smart contracts enforce rules that cannot be bypassed — not by any administrator
✓ A complete custody chain for a food lot is provable from on-chain events alone
✓ The network survives 1 node failure, stalls at 2 (QBFT fault tolerance: ⌊(n-1)/3⌋)
✓ Restarting from scratch is deterministic — same genesis, same keys, same network
```

| File | Purpose |
|---|---|
| `generate.sh` | One-time bootstrap — generates keys and genesis block |
| `qbftConfigFile.json` | Input to the generator — defines chain parameters |
| `networkFiles/genesis.json` | Block 0 — the immutable starting state of the chain |
| `networkFiles/keys/` | Validator private keys — never regenerate after network is live |
| `docker-compose.yml` | 4 Besu nodes + block explorer |
| `contracts/ProductLot.sol` | First smart contract — lot registration and custody |
| `deployments/local.json` | Deployed contract address — used by Phase 4 API |

---

## What you have observed

| Problem | How blockchain solves it |
|---|---|
| Six weeks to trace a contamination | Provenance is queryable in milliseconds from on-chain events |
| Each org stores data in its own system | All orgs write to the same shared ledger |
| Any party can quietly edit their records | Transactions are immutable once committed — no admin can change them |
| You must trust the intermediary's data | Rules are enforced by code running on every node simultaneously |
| Single point of failure | 4 independent validators — 1 can fail, network keeps running |

---

## Cost breakdown

| Resource | Cost |
|---|---|
| Docker containers | $0 |
| Besu (open source) | $0 |
| Hardhat (open source) | $0 |
| **Total Phase 0** | **$0** |

---

[Back to main README](../README.md) | [Next: Phase 1 — Azure Foundations](../phase-1-terraform/README.md)
