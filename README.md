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

The GKE Platform Engineering Lab builds a Kubernetes platform from scratch. The AWS Migration Lab moves a monolith to the cloud. This lab introduces a fundamentally different computing model: **multiple untrusting organisations share the same database, and no single party controls it.**

You will learn how a private Ethereum network works, how smart contracts encode business rules, how Azure services wrap a blockchain network for production, and how to connect on-chain events to off-chain systems. Every Azure service is introduced because the business needs it — not because it appears in a syllabus.

---

## The network — what we build

FreshTrack runs a private Ethereum network using [Hyperledger Besu](https://besu.hyperledger.org/) — an enterprise-grade Ethereum client by the Linux Foundation. Unlike the public Ethereum mainnet, this network:

- Has known, permissioned validators (FreshTrack + consortium partners)
- Uses Proof of Authority consensus (QBFT) — no mining, no cryptocurrency
- Produces blocks every 2 seconds with near-instant finality
- Is fully compatible with standard Ethereum tooling (ethers.js, Hardhat, MetaMask)

```
FreshTrack Consortium Network

  Organisation A           Organisation B           Organisation C
  (FreshTrack)             (SuperCo Retail)          (ColdChain Logistics)
       │                         │                          │
  ┌────┴────┐               ┌────┴────┐                ┌────┴────┐
  │  Besu   │               │  Besu   │                │  Besu   │
  │  Node   │◄─────────────►│  Node   │◄──────────────►│  Node   │
  │ (AKS)   │               │ (AKS)   │                │ (AKS)   │
  └─────────┘               └─────────┘                └─────────┘
       │                         │                          │
       └─────────────────────────┴──────────────────────────┘
                                 │
                      ┌──────────┴──────────┐
                      │  Smart Contracts    │
                      │  - ProductLot.sol   │
                      │  - TraceEvent.sol   │
                      │  - Recall.sol       │
                      └─────────────────────┘
```

---

## Phases at a glance

| Phase | Title | What you build | Azure / Tech introduced |
|---|---|---|---|
| 0 | Local Besu Network | 4-node QBFT network on your laptop | Hyperledger Besu, QBFT, docker-compose |
| 1 | Azure Foundations | VNet, AKS, ACR, Key Vault, Terraform state | VNet, AKS, ACR, Azure Key Vault, Terraform |
| 2 | Besu Network on AKS | Production-grade Besu StatefulSets | AKS StatefulSets, PersistentVolumes, ConfigMaps |
| 3 | Smart Contracts | Solidity contracts compiled and deployed on-chain | Solidity, Hardhat, ABI, ethers.js |
| 4 | API Service | REST API that reads and writes to the blockchain | Node.js, ethers.js, Helm, AKS |
| 5 | CI/CD | Automated contract deployment + container builds | GitHub Actions, OIDC federation, ACR |
| 6 | Key Management | Wallets and node keys in Azure Key Vault | Azure Key Vault, Managed Identity |
| 7 | Event Streaming | On-chain events pushed to off-chain systems | Azure Event Hub, Azure Functions |
| 8 | API Gateway | Public-facing API with rate limiting and auth | Azure API Management |
| 9 | Observability | Metrics, logs, and alerts across all nodes | Azure Monitor, Log Analytics, Application Insights |
| 10 | Multi-Org Network | A second organisation joins the consortium | Permissioning contract, network governance |
| 11 | Security & Compliance | Threat detection, policy enforcement, audit logs | Azure Defender, Azure Policy, audit trail |
| 12 | Production Patterns | Multi-region, HA validators, DR runbook | Multi-region AKS, QBFT ≥4, cost model |

---

## Prerequisites

| Tool | Purpose |
|---|---|
| `docker` + `docker compose` | Run the local network in Phase 0 |
| `node` 20+ | Smart contract compilation (Hardhat) and the API |
| `az` CLI | Interact with Azure from the terminal |
| `terraform` 1.7+ | Provision all infrastructure as code |
| `kubectl` | Kubernetes CLI for Phase 2 onwards |
| `helm` | Kubernetes package manager |

**Azure account requirements:**
- An Azure subscription with billing enabled
- A user with Contributor + User Access Administrator on the subscription
- Estimated cost: ~$4–34/day when resources are running — always `az aks stop` or `terraform destroy` when not working

**No prior blockchain or Azure experience required.** Each phase introduces the technology you need as you need it, with the context of why it exists.

---

## Ethereum concepts you will learn

| Concept | What it means in FreshTrack |
|---|---|
| **Wallet** | Each organisation has a private key — it signs every transaction they submit |
| **Smart contract** | A program deployed on-chain — `ProductLot.sol` enforces that only the farm that created a lot can update it |
| **Transaction** | Any state change — registering a lot, recording a transfer, issuing a recall |
| **Event** | A log emitted by a smart contract — FreshTrack listens for `RecallIssued` events to push real-time alerts |
| **ABI** | The interface that describes a contract's functions — your API uses it to call on-chain code |
| **Block** | A batch of committed transactions, produced every 2 seconds in QBFT |
| **Consensus** | QBFT — validators take turns proposing blocks; ⅔ must agree before a block is committed |

---

## Phase 0 — Local Besu Network

### Business context

Before spending a cent on Azure, the engineering team needs to prove the concept works. They spin up a 4-node network locally, deploy the first smart contract, and demonstrate end-to-end traceability in a meeting room with no internet connection.

### What you build

A fully functional QBFT Ethereum network on your laptop with 4 validator nodes and a block explorer. You deploy a `ProductLot` contract and write your first on-chain trace event.

### Challenges

1. **Bootstrap the network config** — run `bash generate.sh` to generate node keys and a genesis block with the correct QBFT validator set
2. **Start the network** — `docker compose up -d` and verify all 4 nodes are running and peered
3. **Open the block explorer** at `http://localhost:25000` — confirm blocks are being produced every 2 seconds
4. **Query the RPC endpoint** — use `curl` to call `eth_blockNumber` and `qbft_getValidatorsByBlockNumber` on `http://localhost:8545`
5. **Compile the first contract** — install Hardhat, write `ProductLot.sol`, and compile with `npx hardhat compile`
6. **Deploy on-chain** — write a Hardhat deploy script and deploy `ProductLot` to the local network
7. **Register a product lot** — call the contract's `register()` function from a Node.js script using ethers.js
8. **Record a trace event** — call `transfer()` to hand the lot from the farm to the logistics company
9. **Verify immutability** — attempt to update a lot from the wrong wallet and confirm the transaction reverts
10. **Shut down cleanly** — `docker compose down -v` and confirm no state persists on restart

### Expected outcome

- 4-node QBFT network running locally, producing blocks
- `ProductLot.sol` deployed, address recorded in a `deployments/local.json` file
- A Node.js script that registers a lot and traces it through two custody transfers

---

## Phase 1 — Azure Foundations

### Business context

The local proof of concept passed. The consortium partners have signed on. Now FreshTrack needs to provision the Azure infrastructure that will host the production network — but it must be reproducible, version-controlled, and cost-controlled from day one.

### What you build

Terraform modules for VNet, AKS, ACR, and Azure Key Vault. Remote Terraform state in Azure Storage. A `dev` environment fully provisioned from code.

### Challenges

1. **Bootstrap Terraform state** — create an Azure Storage Account and container for Terraform state manually (this is a one-time bootstrapping step)
2. **Write a VNet module** — create a VNet with a dedicated subnet for AKS nodes and a subnet for private endpoints
3. **Write an AKS module** — provision a 2-node AKS cluster (`Standard_D2s_v3`) with a system-assigned identity
4. **Write an ACR module** — provision a Basic ACR and grant the AKS cluster `AcrPull` rights via a role assignment
5. **Write a Key Vault module** — provision a Key Vault with soft-delete, purge protection, and RBAC authorization mode
6. **Wire the modules together** — create a `dev/main.tf` that calls all four modules with `dev`-specific variables
7. **Apply the configuration** — `terraform init && terraform apply` and verify all resources appear in the Azure portal
8. **Tag every resource** — add `Project = "freshtrack"`, `Phase = "1"`, `Environment = "dev"` to all resources
9. **Connect kubectl** — `az aks get-credentials` and confirm `kubectl get nodes` shows 2 Ready nodes
10. **Destroy and rebuild** — `terraform destroy` then `terraform apply` to confirm the configuration is fully idempotent

### Expected outcome

- Terraform modules for VNet, AKS, ACR, Key Vault under `phase-1-terraform/modules/`
- `dev/` environment provisioned from code, all resources tagged
- `kubectl get nodes` returns 2 Ready nodes

---

## Phase 2 — Besu Network on AKS

### Business context

The consortium agreement is signed. FreshTrack deploys the validator network on Kubernetes so that each organisation's node can be managed independently, restarted without downtime, and upgraded without coordination.

### What you build

A Helm chart for a Besu StatefulSet. 4 validator pods with persistent volumes, a ConfigMap for genesis and node config, and a headless service for peer discovery.

### Challenges

1. **Store node keys in Kubernetes secrets** — create one secret per validator containing its private key
2. **Write a Genesis ConfigMap** — mount the QBFT `genesis.json` generated in Phase 0 as a ConfigMap
3. **Write a Besu StatefulSet** — 4 replicas, each mounting its own key secret and the genesis ConfigMap, with a `PersistentVolumeClaim` for chain data
4. **Configure peer discovery** — use a headless Kubernetes service and static enodes so validators find each other on startup
5. **Expose the RPC port** — create a ClusterIP service for JSON-RPC on port 8545
6. **Deploy with Helm** — package the above into a Helm chart and install with `helm upgrade --install`
7. **Verify consensus** — `kubectl exec` into a pod and call `qbft_getValidatorsByBlockNumber` — confirm all 4 validators are active
8. **Verify block production** — query `eth_blockNumber` twice, 5 seconds apart — confirm the block number increments
9. **Simulate a node failure** — delete one pod and confirm the network continues producing blocks (QBFT tolerates 1 faulty node out of 4)
10. **Expose metrics** — add `--metrics-enabled` to the Besu config and confirm the `/metrics` endpoint returns Prometheus-format output

### Expected outcome

- Besu Helm chart under `phase-2-besu-aks/`
- 4 validator pods running on AKS, peered and producing blocks
- Network survives a single pod deletion without stopping

---

## Phase 3 — Smart Contracts

### Business context

The network is running. Now it needs to do something useful. FreshTrack's legal team has defined the rules: only a certified farm can register a lot, only the current custodian can transfer it, and a recall can only be issued by FreshTrack itself. These rules are encoded in Solidity and enforced on-chain — no backend API can bypass them.

### What you build

Three Solidity contracts, a Hardhat project, and deployment scripts targeting the AKS-hosted network.

### Challenges

1. **Set up Hardhat** — `npm init` + `npm install --save-dev hardhat` + `npx hardhat init` in `phase-3-contracts/`
2. **Write `ProductLot.sol`** — a contract that stores lot metadata (id, crop type, farm address, harvest date), emits a `LotRegistered` event, and restricts registration to an `ADMIN_ROLE`
3. **Write `TraceEvent.sol`** — records custody transfers (from address, to address, location, timestamp), emits `CustodyTransferred`, and enforces that only the current custodian can transfer
4. **Write `Recall.sol`** — allows FreshTrack to mark a lot as recalled, emits `RecallIssued`, and makes the recall status queryable on-chain
5. **Write unit tests** — test the happy path and all revert conditions for each contract using Hardhat + ethers.js
6. **Write deploy scripts** — deploy all three contracts in order and write their addresses to `deployments/dev.json`
7. **Deploy to AKS network** — port-forward the Besu RPC and deploy from your local machine: `npx hardhat run scripts/deploy.js --network dev`
8. **Interact via the console** — use `npx hardhat console` to register a test lot, transfer it twice, and issue a recall
9. **Verify events** — query the `RecallIssued` event logs and confirm the contaminated lot appears
10. **Measure gas** — run `npx hardhat test --reporter gas` and record the gas cost of each operation

### Expected outcome

- Three Solidity contracts with full unit test coverage
- Deployed to the AKS-hosted Besu network
- `deployments/dev.json` with contract addresses for Phase 4

---

## Phase 4 — API Service

### Business context

Smart contracts are deployed. But the consortium partners — farmers, logistics managers, retail store staff — are not going to call Ethereum RPC methods directly. FreshTrack builds a REST API that translates business actions (register a lot, transfer custody, issue a recall, look up provenance) into signed blockchain transactions.

### What you build

A Node.js/Express API packaged as a Docker container, deployed on AKS via Helm, that reads and writes to the smart contracts.

### Challenges

1. **Scaffold the API** — `express`, `ethers`, `dotenv` — one route file per contract
2. **Implement `POST /lots`** — validate the request body, load the contract ABI from `deployments/dev.json`, sign and send a `register()` transaction
3. **Implement `POST /trace`** — sign and send a `transfer()` transaction; return the transaction hash
4. **Implement `POST /recall`** — sign and send a `recall()` transaction; return the affected lot IDs
5. **Implement `GET /lot/:id`** — query all `CustodyTransferred` events for a lot and return the full provenance chain as JSON
6. **Implement `GET /health`** — return the current block number as a liveness indicator
7. **Write a Dockerfile** — multi-stage build, non-root user, minimal final image
8. **Push to ACR** — `az acr build` to build and push the image to the ACR provisioned in Phase 1
9. **Write a Helm chart** — Deployment, Service, ConfigMap for contract addresses, and a Secret for the signing wallet private key
10. **Deploy and smoke test** — `helm upgrade --install freshtrack-api` and test all endpoints via `kubectl port-forward`

### Expected outcome

- REST API running on AKS, all 4 endpoints working
- `GET /lot/:id` returns a complete provenance chain for a registered lot
- Container image in ACR tagged with the git commit SHA

---

## Phase 5 — CI/CD Pipeline

### Business context

Three consortium partners are now submitting contract changes. Every merge to `main` should automatically test the contracts, build the API image, and redeploy — without storing a single AWS or Azure key in GitHub.

### What you build

A GitHub Actions pipeline with OIDC federation to Azure. Smart contracts are tested and deployed on every push. The API image is built, scanned, pushed to ACR, and the Helm chart is updated automatically.

### Challenges

1. **Configure OIDC federation** — create an Azure AD App Registration, add a federated credential for GitHub Actions, and grant it Contributor on the subscription
2. **Write a `contracts.yml` workflow** — on push to `phase-3-contracts/`, run `npx hardhat test` and fail the build on any test failure
3. **Write a `api.yml` workflow** — on push to `phase-4-api/`, build the Docker image with `az acr build`, scan with Defender for Containers, and fail on critical CVEs
4. **Add a deploy step** — after a successful image build, update the Helm `values.yaml` image tag and run `helm upgrade`
5. **Add a contract deploy step** — after tests pass on `main`, run the Hardhat deploy script against the dev network and commit the updated `deployments/dev.json`
6. **Write a `terraform.yml` workflow** — on push to `phase-1-terraform/`, run `terraform fmt`, `terraform validate`, and `terraform plan` (apply only on manual approval)
7. **Add pre-commit hooks** — `solhint` for Solidity linting, `hadolint` for Dockerfile linting, `tflint` for Terraform
8. **Test the full pipeline** — push a contract change and verify: tests run → contract deploys → API redeploys with new ABI → `GET /lot/:id` still works
9. **Simulate a failing test** — break a contract test and confirm the pipeline stops before any deployment
10. **Review the pipeline run** — verify no secrets appear in any log output

### Expected outcome

- Three GitHub Actions workflows, all passing
- No static Azure credentials in the repository — only OIDC
- A broken test blocks all deployment steps

---

## Phase 6 — Key Management

### Business context

During the Phase 5 demo, a consortium partner asks: "Where is the private key that signs our transactions?" The answer — a Kubernetes Secret with a base64-encoded value — ends the meeting early. FreshTrack integrates Azure Key Vault so that no signing key ever touches a file, an environment variable, or a Kubernetes manifest.

### What you build

All node keys and signing wallets moved to Azure Key Vault. The API fetches them at runtime using the pod's Managed Identity — no credentials configured anywhere.

### Challenges

1. **Enable Workload Identity on AKS** — upgrade the cluster with `--enable-oidc-issuer` and `--enable-workload-identity`
2. **Create a GCP service account equivalent** — create an Azure Managed Identity for the API pods
3. **Store node keys in Key Vault** — import each validator's private key as a Key Vault Secret, named `besu-node-{1..4}-key`
4. **Store the API signing wallet** — import the API's transaction-signing private key as `freshtrack-api-signer`
5. **Grant Key Vault access** — assign `Key Vault Secrets User` to the Managed Identity
6. **Update the API** — replace `process.env.PRIVATE_KEY` with a `@azure/keyvault-secrets` call at startup
7. **Update the Helm chart** — add the Workload Identity annotations to the ServiceAccount; remove the private key Secret
8. **Update Besu StatefulSets** — use the Azure Key Vault CSI driver to mount node keys as files at pod startup
9. **Rotate a key** — update a secret in Key Vault and restart the pod; verify the new key is loaded without any manifest change
10. **Verify no secrets in cluster** — `kubectl get secrets -A` and confirm no private keys remain in Kubernetes Secrets

### Expected outcome

- All private keys stored in Key Vault, none in Kubernetes or environment variables
- API and Besu nodes start and sign transactions using keys fetched from Key Vault at runtime
- Key rotation requires only updating Key Vault — no manifest changes

---

## Phase 7 — Event Streaming

### Business context

SuperCo Retail's warehouse management system needs to react to `RecallIssued` events in real time — automatically quarantining stock within seconds of a recall being issued on-chain. FreshTrack cannot give every partner direct access to the Ethereum RPC. Instead, it builds an event bridge: on-chain events flow into Azure Event Hub, and partner systems subscribe to the stream.

### What you build

A Node.js event listener that subscribes to smart contract events and publishes them to Azure Event Hub. An Azure Function that consumes the stream and triggers a downstream notification.

### Challenges

1. **Provision Event Hub** — create a Namespace and two Hubs in Terraform: `trace-events` and `recall-alerts`
2. **Write an event listener service** — a Node.js process using `ethers.js` `contract.on()` that listens for `CustodyTransferred` and `RecallIssued` events
3. **Publish to Event Hub** — use `@azure/event-hubs` to publish each event as a JSON message to the correct hub
4. **Deploy the listener on AKS** — write a Helm chart for the listener Deployment; it should auto-restart if the RPC connection drops
5. **Write an Azure Function** — triggered by Event Hub, logs the recall event and calls a mock notification endpoint (POST to a webhook)
6. **Test end-to-end** — issue a recall via `POST /recall`, wait 5 seconds, confirm the Function was triggered and the webhook received the notification
7. **Handle missed events** — simulate a listener restart and verify it replays events from the last processed block (use a ConfigMap to persist the last block number)
8. **Add a dead-letter scenario** — publish a malformed event and verify it lands in the Event Hub dead-letter queue, not silently dropped
9. **Monitor throughput** — view the Event Hub metrics in the Azure portal and confirm event counts match transaction counts
10. **Tear down safely** — delete the Function and confirm trace events continue flowing to Event Hub without interruption

### Expected outcome

- On-chain `RecallIssued` events appear in Azure Event Hub within 5 seconds
- Azure Function triggers on each recall and calls the mock webhook
- Listener recovers from a pod restart without losing events

---

## Phase 8 — API Gateway

### Business context

FreshTrack is ready to onboard external integrators — a food safety regulator wants API access to query lot provenance, and a supermarket chain's mobile app wants to scan a QR code and get a lot's full history. These consumers should not hit the Ethereum RPC directly. They need rate limiting, API keys, and a stable versioned contract.

### What you build

Azure API Management in front of the FreshTrack REST API, with policies for rate limiting, API key authentication, and response caching on read-only endpoints.

### Challenges

1. **Provision APIM** — add an API Management instance (Developer tier) to the Terraform configuration
2. **Import the API** — define the FreshTrack API in APIM using an OpenAPI spec generated from the Express routes
3. **Add a rate limiting policy** — restrict each consumer to 100 calls per minute on all endpoints
4. **Add API key authentication** — require a `Ocp-Apim-Subscription-Key` header; create two subscriptions (regulator, mobile-app)
5. **Add response caching** — cache `GET /lot/:id` responses for 30 seconds to reduce blockchain RPC calls
6. **Add a transformation policy** — strip internal fields (transaction hash, gas used) from responses before they reach external consumers
7. **Test rate limiting** — send 110 requests in 60 seconds and verify the 101st returns HTTP 429
8. **Test caching** — call `GET /lot/:id` twice within 30 seconds and verify the second response is served from cache (check APIM trace headers)
9. **Expose a developer portal** — configure the APIM developer portal and verify the API documentation is publicly browsable
10. **Write a Terraform module** — codify the APIM resource, API import, and policies so it is reproducible

### Expected outcome

- All external traffic to FreshTrack API flows through APIM
- Rate limiting, API keys, and caching all verified
- Full API definition in Terraform

---

## Phase 9 — Observability

### Business context

The network is running with three consortium partners. One morning, a validator node stops proposing blocks — but nobody notices for four hours because the block explorer is only checked manually. FreshTrack needs automated monitoring: metrics for every node, alerts when block production stalls, and logs searchable across all containers.

### What you build

Azure Monitor scraping Besu Prometheus metrics, Log Analytics aggregating logs from all pods, Application Insights tracing API requests, and alert rules that fire when the network is unhealthy.

### Challenges

1. **Enable Container Insights** — add the Log Analytics workspace and enable the AKS monitoring add-on in Terraform
2. **Enable Besu metrics** — confirm `--metrics-enabled` is set on all nodes and the `/metrics` endpoint is reachable via a ClusterIP service
3. **Configure Azure Monitor managed Prometheus** — enable the Prometheus scraping add-on on AKS and target the Besu metrics services
4. **Import a Grafana dashboard** — deploy Azure Managed Grafana, connect it to the Prometheus workspace, and import the Besu community dashboard
5. **Create a block production alert** — write a Prometheus alert rule that fires if `ethereum_blockchain_height` does not increase for 60 seconds
6. **Create a peer count alert** — fire an alert if any node has fewer than 2 connected peers
7. **Add Application Insights to the API** — instrument the Node.js API with `applicationinsights` SDK; trace all incoming requests and blockchain calls
8. **Query logs across pods** — use Log Analytics to write a KQL query that shows all API errors (HTTP 5xx) in the last hour across all API pod replicas
9. **Simulate an incident** — delete a validator pod and verify the alert fires within 2 minutes, then auto-resolves when the pod restarts
10. **Create a runbook** — document the alert, its meaning, and the remediation steps in `phase-9-observability/runbook.md`

### Expected outcome

- Block production alert fires within 2 minutes of a validator going down
- Grafana dashboard shows live block height, peer count, and transaction throughput for all 4 nodes
- API traces visible in Application Insights with end-to-end latency breakdown

---

## Phase 10 — Multi-Org Network

### Business context

ColdChain Logistics wants to run their own validator node — not just use FreshTrack's. They will add a fifth node, but they refuse to give FreshTrack admin access to their infrastructure. The network needs a governance model where existing validators vote on whether to admit a new one, encoded in the QBFT permissioning contract itself.

### What you build

A second AKS cluster (simulating ColdChain's infrastructure), a fifth Besu node joining the existing network, and a governance flow where the existing 4 validators vote to admit the new one.

### Challenges

1. **Provision a second AKS cluster** — add a `coldchain` environment to Terraform, separate VNet, separate Key Vault
2. **Generate a new node key** — create the new validator's key, store it in ColdChain's Key Vault
3. **Configure the new node as a peer** — point it at the FreshTrack bootnode, confirm it syncs the chain without yet being a validator
4. **Propose the new validator** — from an existing validator node, call `qbft_proposeValidatorVote` to nominate the new address
5. **Cast votes** — repeat the vote from 2 more of the 4 existing validators (QBFT requires a majority)
6. **Confirm validator admission** — call `qbft_getValidatorsByBlockNumber` and confirm the new address appears
7. **Write a permissioning contract** — deploy an `AccountIngress.sol` that restricts which addresses may submit transactions (allowlist managed by FreshTrack)
8. **Add ColdChain to the allowlist** — call `addAccount()` on the permissioning contract with ColdChain's transaction signing address
9. **Verify permissioning** — attempt a transaction from an address not on the allowlist and confirm it is rejected
10. **Document the governance process** — write `phase-10-multiorg/governance.md` describing how future organisations join and leave the network

### Expected outcome

- 5-node network with ColdChain running a validator on separate AKS infrastructure
- Transaction permissioning enforced on-chain
- Governance process documented and reproducible

---

## Phase 11 — Security & Compliance

### Business context

A food safety regulator requests FreshTrack's security posture report. The engineering team needs to demonstrate: that container images are free of critical CVEs, that every on-chain action is auditable, that network policies prevent lateral movement between pods, and that no credentials are accessible outside of their intended scope.

### What you build

Microsoft Defender for Containers enabled, Azure Policy enforcing container security standards, network policies isolating the Besu pods from the API pods, and a full audit log of every blockchain transaction tied back to an authenticated user.

### Challenges

1. **Enable Defender for Containers** — activate it via Terraform and review the initial findings in Microsoft Defender for Cloud
2. **Remediate a Defender finding** — address the highest-severity finding reported against the AKS cluster
3. **Enforce a no-privileged-containers policy** — assign the built-in Azure Policy `Kubernetes cluster should not allow privileged containers` to the AKS scope
4. **Write and apply Kubernetes NetworkPolicies** — isolate the Besu pods (only accept traffic from other Besu nodes and the API), isolate the API (only accept traffic from APIM)
5. **Enable Kubernetes audit logs** — configure the AKS diagnostic settings to send API server audit logs to Log Analytics
6. **Write a KQL query for suspicious access** — detect any `exec` into a Besu pod in the last 7 days using the audit logs
7. **Add transaction-level audit** — update the API to log `{ user, action, lotId, txHash, timestamp }` to Log Analytics on every write operation
8. **Verify image scanning** — push an image with a known critical CVE to ACR and confirm Defender blocks the deployment via admission control
9. **Run a compliance report** — use Azure Policy Compliance to generate a report showing all resources are compliant with the applied policies
10. **Write a security runbook** — document how to respond to a compromised validator key: revoke in Key Vault, vote it out of the validator set, rotate to a new key

### Expected outcome

- Zero critical CVEs in any running container image
- Network policies verified (blocked cross-namespace traffic confirmed with `kubectl exec` tests)
- Full audit trail: every API call linked to a blockchain transaction in Log Analytics

---

## Phase 12 — Production Patterns

### Business context

FreshTrack is about to go live with the full consortium. The CTO presents a list of questions: What happens if the Azure East US region goes down? What is the RTO if the AKS cluster is destroyed? How many validators can fail before the network stops? How much does this cost per month at scale? The engineering team must answer all of them — with tested runbooks, not estimates.

### What you build

A second region (West Europe) running 2 additional validator nodes, a documented disaster recovery runbook, a chaos engineering scenario, and a full production cost model.

### Challenges

1. **Provision a second region** — add a `westeurope` environment to Terraform with a second AKS cluster and 2 validator nodes
2. **Cross-region peer discovery** — configure the 2 new nodes as peers using public IP enodes; verify they sync the chain
3. **Test QBFT fault tolerance** — with 6 validators running, stop 2 simultaneously and confirm the network continues (QBFT tolerates ⌊(n−1)/3⌋ failures)
4. **Write a disaster recovery runbook** — document how to recover from: (a) AKS cluster destruction, (b) Key Vault accidental deletion, (c) full region outage
5. **Test the runbook** — simulate a full `terraform destroy` of the `eastus` environment; follow the runbook and measure RTO
6. **Implement AKS stop/start automation** — write an Azure Function (timer-triggered) that stops non-production AKS clusters outside working hours
7. **Profile production load** — use a load test script to simulate 100 concurrent trace events and measure transaction throughput (tx/sec) and API p99 latency
8. **Build the cost model** — enumerate every Azure resource, its SKU, and its daily cost; identify the top 3 cost drivers
9. **Propose a cost optimisation** — replace at least one resource with a cheaper equivalent (e.g., Dev/Test AKS pricing, reserved instances) and quantify the saving
10. **Write the architecture decision record** — `docs/decisions/adr-001-besu-over-fabric.md` explaining why Hyperledger Besu was chosen over Hyperledger Fabric for this use case

### Expected outcome

- 6-node network across 2 Azure regions, surviving 2 simultaneous validator failures
- DR runbook tested — RTO measured and documented
- Full production cost model with at least one optimisation applied

---

## Cost breakdown

All prices are Azure on-demand rates in East US as of 2026. Destroy resources when not actively working.

### Resource pricing reference

| Resource | SKU | $/hour | $/day |
|---|---|---|---|
| AKS nodes | Standard_D2s_v3 × 2 | $0.096 each | $2.30 each |
| AKS nodes | Standard_D4s_v3 × 2 | $0.192 each | $4.61 each |
| Azure Key Vault | Standard | — | ~$0.03 |
| Azure Container Registry | Basic | — | $0.17 |
| Azure Event Hub | Standard 1 TU | — | $0.90 |
| Azure API Management | Developer | — | $0.07 |
| Log Analytics | ~1 GB/day ingested | — | $2.30 |
| Azure Managed Grafana | Standard | — | $0.68 |
| Azure Managed Prometheus | — | — | $0.90 |
| Azure Functions | Consumption (<1M calls) | — | ~$0 |
| Defender for Containers | per node | — | $0.60 per node |

### Phase-by-phase cost table

| Phase | Resources added | $/day | Cumulative $/day |
|---|---|---|---|
| **0** | Local Docker only | $0 | **$0** |
| **1** | VNet, AKS (2 nodes D2s_v3), ACR, Key Vault | +$5.10 | **$5.10** |
| **2–4** | + 4 Besu nodes (within existing AKS pool) | +$0.20 | **$5.30** |
| **5** | ACR image storage (~10 images) | +$0.10 | **$5.40** |
| **6** | Key Vault operations (included above) | ~$0 | **$5.40** |
| **7** | + Event Hub Standard (1 TU) | +$0.90 | **$6.30** |
| **8** | + API Management Developer tier | +$0.07 | **$6.37** |
| **9** | + Log Analytics, Managed Grafana, Managed Prometheus | +$3.88 | **$10.25** |
| **10** | + Second AKS cluster (2 nodes D2s_v3) | +$4.60 | **$14.85** |
| **11** | + Defender for Containers (4 nodes) | +$2.40 | **$17.25** |
| **12** | + West Europe region (2 nodes D4s_v3) | +$9.22 | **$26.47** |

### Cost control

```bash
# Stop AKS between sessions (keeps cluster config, stops node billing)
az aks stop --name freshtrack-aks --resource-group freshtrack-rg

# Resume
az aks start --name freshtrack-aks --resource-group freshtrack-rg

# Destroy everything at end of a phase
cd phase-X-*/terraform
terraform destroy -auto-approve
```

**Biggest cost driver:** AKS node pools. Two `Standard_D2s_v3` nodes cost ~$140/month running continuously. Stop the cluster after every session.

---

## Azure certifications roadmap

| Certification | After completing | Key coverage in this lab |
|---|---|---|
| **AZ-900** (Azure Fundamentals) | Phase 5 | AKS, ACR, Key Vault, Event Hub, RBAC, ARM |
| **AZ-104** (Azure Administrator) | Phase 8 | VNet, AKS, RBAC, Monitor, Policy, Key Vault, APIM |
| **AZ-204** (Azure Developer) | Phase 10 | Event Hub, Functions, Key Vault SDK, APIM, App Insights |
| **AZ-305** (Azure Solutions Architect Expert) | Phase 12 | Multi-region AKS, DR, cost optimisation, identity, governance |

---

## How this lab fits in the series

| Lab | Cloud | Pattern | What you learn |
|---|---|---|---|
| [platform-engineering-lab-gke](../platform-engineering-lab-gke) | GCP | Build from scratch | Kubernetes platform engineering, GitOps, observability |
| [cloud-migration-lab-aws](../cloud-migration-lab-aws) | AWS | Strangler Fig migration | Migrating a monolith, managed AWS services |
| **blockchain-lab-azure** | **Azure** | **Consortium network** | **Blockchain, smart contracts, multi-org trust** |

Each lab stands alone. Together they cover the three major cloud providers and three fundamental cloud engineering patterns.

---

## Repository structure

```
blockchain-lab-azure/
├── phase-0-local/          # Docker Compose — 4-node QBFT network
├── phase-1-terraform/      # Azure foundations (VNet, AKS, ACR, Key Vault)
├── phase-2-besu-aks/       # Besu Helm chart, StatefulSets
├── phase-3-contracts/      # Solidity contracts, Hardhat
├── phase-4-api/            # Node.js API, ethers.js, Helm chart
├── phase-5-cicd/           # GitHub Actions workflows
├── phase-6-keyvault/       # Managed Identity, Key Vault integration
├── phase-7-events/         # Event Hub, Azure Functions
├── phase-8-apim/           # API Management policies
├── phase-9-observability/  # Azure Monitor, Log Analytics, Grafana
├── phase-10-multiorg/      # Second org joins, governance contract
├── phase-11-security/      # Defender, Policy, audit
├── phase-12-production/    # Multi-region, HA, DR runbook
└── README.md
```
