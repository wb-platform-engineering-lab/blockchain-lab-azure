# Blockchain Lab — Azure

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![Azure](https://img.shields.io/badge/Azure-Cloud-0078D4?logo=microsoftazure&logoColor=white)
![Ethereum](https://img.shields.io/badge/Ethereum-Besu-3C3C3D?logo=ethereum&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-1.7+-7B42BC?logo=terraform&logoColor=white)
![Solidity](https://img.shields.io/badge/Solidity-0.8-363636?logo=solidity&logoColor=white)
![Phases](https://img.shields.io/badge/Phases-12-blue)
![Pattern](https://img.shields.io/badge/Pattern-Private%20Ethereum%20Network-green)

## Enterprise Blockchain on Azure — From Zero to Production

---

> **FreshTrack — 47 million food products. 6 weeks to trace a contamination.**
>
> In October 2024, a romaine lettuce outbreak hospitalised 218 people across twelve countries. The lettuce was traced back to a single irrigation reservoir in Arizona — but it took six weeks and a federal investigation to get there. In those six weeks, supermarkets pulled every variety of romaine from their shelves, farmers destroyed healthy crops waiting for clearance, and consumers stopped buying salad entirely.
>
> The economic damage: $1.4 billion in destroyed produce, 6,000 workers temporarily laid off, three supermarket chains facing class-action lawsuits.
>
> FreshTrack's CTO had been pitching blockchain-based traceability for three years. After the outbreak, five of the largest supermarket chains in Europe and North America called her in the same week.
>
> The problem was not data. Every actor in the supply chain — farms, logistics companies, cold storage facilities, customs brokers, distribution centres, retail stores — already recorded what they received, when, and from whom. The problem was that each of them recorded it in their own system, in their own format, accessible only to themselves. When something went wrong, you could not reconstruct the chain. You had to make phone calls.
>
> The mandate: *"Build a shared ledger. Every actor writes their events. Nobody controls it. Nobody can rewrite history. And when we get the next contamination alert, we find the source in minutes, not weeks."*

---

## What makes this lab different

The GKE Platform Engineering Lab builds a Kubernetes platform from scratch. The AWS Migration Lab moves a monolith to the cloud. This lab introduces **enterprise blockchain** — a fundamentally different computing model where multiple untrusting organisations share the same database, and no single party controls it.

You will learn:
- How a private Ethereum network works (nodes, consensus, wallets, transactions)
- How smart contracts encode business rules that run on-chain
- How Azure services wrap a blockchain network for production use
- How to build event-driven integrations between on-chain activity and off-chain systems

Azure services are introduced the same way as in the other labs: **because the business needs them.** Key Vault appears when you need to protect private keys. Event Hub appears when retailers need real-time contamination alerts. API Management appears when you need to expose chaincode to a mobile app without exposing the raw Ethereum RPC.

---

## The network — what we will build

FreshTrack runs a **private Ethereum network** using [Hyperledger Besu](https://besu.hyperledger.org/) — an enterprise-grade Ethereum client maintained by the Linux Foundation. Unlike the public Ethereum mainnet, this network:

- Has known, permissioned validators (FreshTrack, the supermarket consortium, the logistics partners)
- Uses Proof of Authority (QBFT consensus) — no mining, no cryptocurrency
- Has near-instant finality (1–2 second block time)
- Is fully private — transactions are not visible to the public internet
- Is fully compatible with standard Ethereum tooling (ethers.js, Hardhat, MetaMask)

```
FreshTrack Consortium Network

  Organisation A          Organisation B          Organisation C
  (FreshTrack)            (SuperCo Retail)         (ColdChain Logistics)
       │                        │                         │
  ┌────┴────┐              ┌────┴────┐               ┌────┴────┐
  │  Besu   │              │  Besu   │               │  Besu   │
  │  Node   │◄────────────►│  Node   │◄─────────────►│  Node   │
  │ (AKS)  │              │ (AKS)  │               │ (AKS)  │
  └─────────┘              └─────────┘               └─────────┘
       │                        │                         │
       └────────────────────────┴─────────────────────────┘
                                │
                     ┌──────────┴──────────┐
                     │  Smart Contracts    │
                     │  - ProductLot.sol   │
                     │  - TraceEvent.sol   │
                     │  - Recall.sol       │
                     └─────────────────────┘
```

---

## The application — FreshTrack Traceability Platform

A Node.js/Express API that reads and writes to the Ethereum network via smart contracts. Supermarket staff scan a QR code on a pallet and the full journey — farm → logistics → cold storage → distribution → store — appears in seconds.

```
freshtrack/
├── contracts/
│   ├── ProductLot.sol        # Register a batch of produce at the farm
│   ├── TraceEvent.sol        # Record a custody transfer (farm → truck → warehouse)
│   └── Recall.sol            # Issue a recall and mark affected lots
├── api/
│   ├── routes/
│   │   ├── lots.js           # POST /lots — register a new product lot
│   │   ├── trace.js          # POST /trace — record a transfer event
│   │   ├── recall.js         # POST /recall — issue a product recall
│   │   └── lookup.js         # GET /lot/:id — full provenance chain
│   ├── services/
│   │   ├── ethereum.js       # ethers.js — connect to Besu node, sign transactions
│   │   ├── keyVault.js       # Azure Key Vault — fetch signing keys at runtime
│   │   └── eventHub.js       # Azure Event Hub — emit recall alerts off-chain
│   └── app.js
├── hardhat.config.js         # Compile and deploy smart contracts
├── Dockerfile
└── package.json
```

---

## Phases

| Phase | Title | Key technologies introduced |
|---|---|---|
| 0 | Local Besu Network | Hyperledger Besu, QBFT, docker-compose, genesis block |
| 1 | Azure Foundations | VNet, AKS, ACR, Azure Key Vault, Terraform, remote state |
| 2 | Besu Network on AKS | Besu StatefulSets, PersistentVolumes, peer discovery, bootnodes |
| 3 | Smart Contracts | Solidity, Hardhat, contract deployment, ABI, ethers.js |
| 4 | API Service | Node.js/Express on AKS, ethers.js, contract interaction, Helm |
| 5 | CI/CD | GitHub Actions + OIDC (no static keys), ACR, automated contract deployment |
| 6 | Key Management | Azure Key Vault (node keys, signing wallets), Managed Identity, IRSA-equivalent |
| 7 | Event Streaming | Azure Event Hub (on-chain events → off-chain alerts), Azure Functions |
| 8 | API Gateway | Azure API Management (expose REST API, rate limiting, auth) |
| 9 | Observability | Azure Monitor, Log Analytics, Application Insights, Besu metrics |
| 10 | Multi-Org Network | Second organisation joins, permissioning contract, network governance |
| 11 | Security & Compliance | Azure Defender for Containers, Azure Policy, transaction audit logs |
| 12 | Production Patterns | Multi-region AKS, HA validators (QBFT ≥4 nodes), DR runbook, cost model |

---

## Phase 0 in detail — what you run on day one

No Azure account needed. Just Docker.

```bash
cd phase-0-local
docker-compose up -d
```

This starts a 4-node QBFT network locally:
- 4 Besu validator nodes (QBFT requires a minimum of 4 for Byzantine fault tolerance)
- A block explorer (Sirato) at `http://localhost:25000`
- A JSON-RPC endpoint at `http://localhost:8545`

You deploy the first smart contract, register a product lot, and trace it — all running locally before touching any cloud service.

---

## Ethereum concepts you will learn

| Concept | What it means in FreshTrack |
|---|---|
| **Wallet** | Each organisation has a private key — it signs every transaction they submit |
| **Smart contract** | A program deployed on-chain — `ProductLot.sol` enforces that only the farm that created a lot can update it |
| **Transaction** | Any state change — registering a lot, recording a transfer, issuing a recall |
| **Event** | A log emitted by a smart contract — FreshTrack listens for `RecallIssued` events to push alerts |
| **ABI** | The interface that describes a contract's functions — your API uses it to call on-chain code |
| **Block** | A batch of transactions, produced every ~2 seconds in QBFT |
| **Consensus** | QBFT — validators take turns proposing blocks; 2/3 must agree before a block is committed |

---

## Azure services — why each one is introduced

| Service | Phase | Why |
|---|---|---|
| AKS | 1–2 | Besu nodes are long-running stateful processes — Kubernetes manages restarts, persistent storage, and peer discovery |
| ACR | 1 | Store the Besu node image and the API container image privately |
| Azure Key Vault | 6 | Besu node keys and transaction signing wallets cannot live in environment variables — Key Vault provides HSM-backed secret storage |
| Managed Identity | 6 | The API pod fetches keys from Key Vault without any stored credentials |
| Azure Event Hub | 7 | Smart contract events are on-chain; Event Hub bridges them to off-chain consumers (email alerts, warehouse management systems) |
| Azure Functions | 7 | Serverless consumer of Event Hub — sends recall notifications without a persistent service |
| Azure API Management | 8 | Hides the raw Ethereum RPC, adds rate limiting, API keys for third-party integrators |
| Azure Monitor | 9 | Besu exposes Prometheus metrics; Azure Monitor scrapes them and fires alerts |
| Log Analytics | 9 | Centralised logs across all nodes and API replicas |

---

## Cost model (East US, on-demand)

| Phases | Components | Daily cost |
|---|---|---|
| 0 | Local only | $0 |
| 1 | VNet, AKS (1 node), ACR | ~$4/day |
| 2–5 | AKS (3 nodes), Besu network, API | ~$9/day |
| 6–8 | + Key Vault, Event Hub, API Management | ~$14/day |
| 9–11 | + Azure Monitor, Log Analytics, Defender | ~$17/day |
| 12 | Multi-region (2× everything) | ~$34/day |

**Key cost tip:** AKS node pools are the biggest cost. Stop the node pool between sessions:
```bash
az aks stop --name freshtrack-aks --resource-group freshtrack-rg
az aks start --name freshtrack-aks --resource-group freshtrack-rg
```

---

## Certification targets

| After phase | Target certification |
|---|---|
| Phase 5 | AZ-900 (Azure Fundamentals) |
| Phase 8 | AZ-104 (Azure Administrator) |
| Phase 10 | AZ-204 (Azure Developer) |
| Phase 12 | AZ-305 (Azure Solutions Architect Expert) |

---

## How this lab fits in the series

| Lab | Cloud | Pattern | What you learn |
|---|---|---|---|
| [platform-engineering-lab-gke](../platform-engineering-lab-gke) | GCP | Build from scratch | Kubernetes platform engineering, GitOps, observability |
| [cloud-migration-lab-aws](../cloud-migration-lab-aws) | AWS | Strangler Fig migration | Migrating a monolith, managed AWS services |
| **blockchain-lab-azure** | **Azure** | **Consortium network** | **Blockchain, smart contracts, multi-org trust** |

Each lab stands alone. They share the philosophy: **learn cloud services by solving real business problems, not by reading feature documentation.**

---

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) ≥ 1.7
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- [Helm](https://helm.sh/docs/intro/install/) ≥ 3.12
- [Node.js](https://nodejs.org/) ≥ 20 (for Hardhat and the API)
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) ≥ 2.60
- An Azure subscription (free tier works through Phase 5)
- Docker (for Phase 0)

---

## Getting started

```bash
git clone https://github.com/wb-platform-engineering-lab/blockchain-lab-azure.git
cd blockchain-lab-azure/phase-0-local
docker-compose up -d
```

Open `http://localhost:25000` — the block explorer shows your network producing blocks.

Then follow `phase-0-local/README.md` to deploy your first smart contract.

---

## Repository structure

```
blockchain-lab-azure/
├── phase-0-local/          # Docker Compose — 4-node QBFT network
├── phase-1-terraform/      # Azure foundations (VNet, AKS, ACR, Key Vault)
├── phase-2-besu-aks/       # Besu StatefulSets, Helm chart
├── phase-3-contracts/      # Solidity contracts, Hardhat config
├── phase-4-api/            # Node.js API, ethers.js, Helm chart
├── phase-5-cicd/           # GitHub Actions workflows
├── phase-6-keyvault/       # Managed Identity, Key Vault integration
├── phase-7-events/         # Event Hub, Azure Functions
├── phase-8-apim/           # API Management policies
├── phase-9-observability/  # Azure Monitor, Log Analytics dashboards
├── phase-10-multiorg/      # Second org joins, governance contract
├── phase-11-security/      # Defender, Policy, audit
├── phase-12-production/    # Multi-region, HA, DR
└── README.md
```
