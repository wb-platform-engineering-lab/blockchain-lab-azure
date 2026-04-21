# Phase 1 — Azure Foundations

> **Azure services introduced:** Resource Group, VNet, AKS, ACR, Azure Key Vault, Storage Account (Terraform state) | **Cost:** ~$5.10/day

---

## Business context

The local proof of concept passed. The board approved the cloud budget. FreshTrack now needs to provision the Azure infrastructure that will host the production blockchain network — but three hard requirements came from the CTO's review:

1. **Reproducible** — any engineer must be able to destroy the environment and rebuild it from code in under 15 minutes. No manual portal clicks.
2. **Version-controlled** — every infrastructure change must be reviewed as a pull request, not applied by hand.
3. **Cost-controlled** — the environment must be destroyable when not in use, and the billing impact of every Terraform `apply` must be visible before it runs.

This phase builds the foundation that every subsequent phase deploys into.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  Azure Subscription                                                          │
│                                                                              │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │  Resource Group: freshtrack-dev-rg                                   │   │
│  │                                                                      │   │
│  │  ┌─────────────────────────────────────────────────────────────┐    │   │
│  │  │  VNet: 10.0.0.0/16                                          │    │   │
│  │  │                                                             │    │   │
│  │  │  ┌────────────────────────┐  ┌──────────────────────────┐  │    │   │
│  │  │  │  AKS Subnet            │  │  Private Endpoint Subnet │  │    │   │
│  │  │  │  10.0.1.0/24           │  │  10.0.2.0/24             │  │    │   │
│  │  │  │                        │  │                          │  │    │   │
│  │  │  │  ┌──────────────────┐  │  │  ┌────────────────────┐ │  │    │   │
│  │  │  │  │  AKS Cluster     │  │  │  │  Key Vault         │ │  │    │   │
│  │  │  │  │  2× D2s_v3 nodes │  │  │  │  Private Endpoint  │ │  │    │   │
│  │  │  │  │                  │  │  │  └────────────────────┘ │  │    │   │
│  │  │  │  │  System Identity │  │  └──────────────────────────┘  │    │   │
│  │  │  │  └──────────────────┘  │                                │    │   │
│  │  │  └────────────────────────┘                                │    │   │
│  │  └─────────────────────────────────────────────────────────────┘    │   │
│  │                                                                      │   │
│  │  ┌───────────────────┐  ┌────────────────────┐                      │   │
│  │  │  ACR              │  │  Key Vault          │                      │   │
│  │  │  (Basic tier)     │  │  (RBAC mode)        │                      │   │
│  │  │                   │  │                     │                      │   │
│  │  │  AKS → AcrPull    │  │  Soft-delete on     │                      │   │
│  │  │  role assignment  │  │  Purge protect on   │                      │   │
│  │  └───────────────────┘  └────────────────────┘                      │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                                                              │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │  Storage Account: freshtracktfstate<suffix>                          │   │
│  │  Container: tfstate                                                  │   │
│  │  (Terraform remote state — outside the resource group it manages)   │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Azure concepts introduced

| Concept | What it means in FreshTrack |
|---|---|
| **Resource Group** | A logical container for all resources in an environment — delete the group to delete everything |
| **VNet** | Azure's virtual private network — isolates FreshTrack's resources from the internet and other tenants |
| **Subnet** | A subdivision of the VNet with its own IP range and security rules |
| **AKS** | Azure Kubernetes Service — managed Kubernetes; Azure handles the control plane, you manage node pools |
| **System-assigned identity** | A Managed Identity automatically created for the AKS cluster — used instead of storing credentials |
| **ACR** | Azure Container Registry — private Docker registry; stores Besu and API container images |
| **AcrPull role** | Grants the AKS cluster permission to pull images from ACR without a username/password |
| **Key Vault** | Managed secrets store — stores Besu node keys and API signing wallets; RBAC controls who can read what |
| **Soft-delete** | Deleted Key Vault secrets are retained for 90 days — prevents accidental permanent loss of node keys |
| **Terraform remote state** | Stores the Terraform state file in Azure Storage so the whole team shares the same view of infrastructure |

---

## Prerequisites

```bash
# Azure CLI
az --version          # 2.57+ recommended
az login              # opens browser auth

# Terraform
terraform version     # 1.7+

# kubectl
kubectl version --client

# Verify your subscription
az account show --query '{name:name, id:id, state:state}'
```

---

## Challenge 1 — Bootstrap Terraform remote state

**Goal:** Create the Storage Account and container that will hold Terraform state. This is the one manual step in the entire lab — everything after this is Terraform.

> **Why manual?** Terraform needs somewhere to store state *before* it can manage infrastructure. The state backend itself cannot be managed by Terraform without a chicken-and-egg problem.

### Step 1: Set environment variables

```bash
export LOCATION="eastus"
export STATE_RG="freshtrack-tfstate-rg"
export STATE_SA="freshtrackstate$(openssl rand -hex 4)"   # must be globally unique
export STATE_CONTAINER="tfstate"
export PROJECT_TAG="freshtrack"

echo "Storage account name: $STATE_SA"   # save this — you will need it in backend.tf
```

### Step 2: Create the resource group and storage account

```bash
# Resource group for state (separate from the resources Terraform manages)
az group create \
  --name "$STATE_RG" \
  --location "$LOCATION" \
  --tags Project=$PROJECT_TAG Purpose=terraform-state

# Storage account — LRS is sufficient for state; it is not production data
az storage account create \
  --name "$STATE_SA" \
  --resource-group "$STATE_RG" \
  --location "$LOCATION" \
  --sku Standard_LRS \
  --kind StorageV2 \
  --min-tls-version TLS1_2 \
  --allow-blob-public-access false \
  --tags Project=$PROJECT_TAG

# Container
az storage container create \
  --name "$STATE_CONTAINER" \
  --account-name "$STATE_SA" \
  --auth-mode login
```

### Step 3: Enable versioning on the state container

Terraform state versioning means you can roll back to the previous state if a bad `apply` corrupts it:

```bash
az storage account blob-service-properties update \
  --account-name "$STATE_SA" \
  --resource-group "$STATE_RG" \
  --enable-versioning true
```

### Step 4: Verify

```bash
az storage container list \
  --account-name "$STATE_SA" \
  --auth-mode login \
  --query '[].name' \
  --output table
```

Expected:

```
Result
--------
tfstate
```

---

## Challenge 2 — Write the VNet module

**Goal:** Write a reusable Terraform module that creates the VNet, AKS subnet, and private-endpoint subnet.

### Step 1: Create the module files

Create `terraform/modules/vnet/main.tf`:

```hcl
resource "azurerm_virtual_network" "main" {
  name                = "${var.project}-${var.environment}-vnet"
  resource_group_name = var.resource_group_name
  location            = var.location
  address_space       = [var.address_space]
  tags                = var.tags
}

resource "azurerm_subnet" "aks" {
  name                 = "aks-subnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.aks_subnet_cidr]
}

resource "azurerm_subnet" "private_endpoints" {
  name                 = "private-endpoints-subnet"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.pe_subnet_cidr]

  private_endpoint_network_policies = "Disabled"
}
```

Create `terraform/modules/vnet/variables.tf`:

```hcl
variable "project"              { type = string }
variable "environment"          { type = string }
variable "resource_group_name"  { type = string }
variable "location"             { type = string }
variable "address_space"        { type = string; default = "10.0.0.0/16" }
variable "aks_subnet_cidr"      { type = string; default = "10.0.1.0/24" }
variable "pe_subnet_cidr"       { type = string; default = "10.0.2.0/24" }
variable "tags"                 { type = map(string); default = {} }
```

Create `terraform/modules/vnet/outputs.tf`:

```hcl
output "vnet_id"              { value = azurerm_virtual_network.main.id }
output "vnet_name"            { value = azurerm_virtual_network.main.name }
output "aks_subnet_id"        { value = azurerm_subnet.aks.id }
output "pe_subnet_id"         { value = azurerm_subnet.private_endpoints.id }
```

---

## Challenge 3 — Write the AKS module

**Goal:** Write a Terraform module that provisions a 2-node AKS cluster with a system-assigned identity. Understand why managed identities replace service principals for cluster auth.

Create `terraform/modules/aks/main.tf`:

```hcl
resource "azurerm_kubernetes_cluster" "main" {
  name                = "${var.project}-${var.environment}-aks"
  resource_group_name = var.resource_group_name
  location            = var.location
  dns_prefix          = "${var.project}-${var.environment}"
  kubernetes_version  = var.kubernetes_version

  # System-assigned identity — Azure manages the credentials automatically
  # No service principal, no client secret rotation
  identity {
    type = "SystemAssigned"
  }

  default_node_pool {
    name                = "system"
    node_count          = var.node_count
    vm_size             = var.node_vm_size
    vnet_subnet_id      = var.aks_subnet_id
    os_disk_size_gb     = 50
    type                = "VirtualMachineScaleSets"

    upgrade_settings {
      max_surge = "10%"
    }
  }

  network_profile {
    network_plugin     = "azure"
    network_policy     = "azure"
    load_balancer_sku  = "standard"
    service_cidr       = "10.100.0.0/16"
    dns_service_ip     = "10.100.0.10"
  }

  # Auto-upgrade patch versions only — avoid surprise minor version upgrades
  automatic_upgrade_channel = "patch"

  tags = var.tags
}
```

Create `terraform/modules/aks/variables.tf`:

```hcl
variable "project"             { type = string }
variable "environment"         { type = string }
variable "resource_group_name" { type = string }
variable "location"            { type = string }
variable "aks_subnet_id"       { type = string }
variable "kubernetes_version"  { type = string; default = "1.29" }
variable "node_count"          { type = number; default = 2 }
variable "node_vm_size"        { type = string; default = "Standard_D2s_v3" }
variable "tags"                { type = map(string); default = {} }
```

Create `terraform/modules/aks/outputs.tf`:

```hcl
output "cluster_id"               { value = azurerm_kubernetes_cluster.main.id }
output "cluster_name"             { value = azurerm_kubernetes_cluster.main.name }
output "kubelet_identity_id"      { value = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id }
output "cluster_identity_id"      { value = azurerm_kubernetes_cluster.main.identity[0].principal_id }
output "kube_config"              {
  value     = azurerm_kubernetes_cluster.main.kube_config_raw
  sensitive = true
}
```

---

## Challenge 4 — Write the ACR module

**Goal:** Provision a private container registry and grant the AKS cluster pull access using a role assignment rather than admin credentials.

Create `terraform/modules/acr/main.tf`:

```hcl
resource "azurerm_container_registry" "main" {
  name                = "${var.project}${var.environment}acr"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.sku
  admin_enabled       = false   # Never enable admin — use role assignments

  tags = var.tags
}

# Grant the AKS kubelet identity permission to pull images
# No credentials stored anywhere — Azure RBAC handles auth
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = var.aks_kubelet_identity_id
}
```

Create `terraform/modules/acr/variables.tf`:

```hcl
variable "project"                 { type = string }
variable "environment"             { type = string }
variable "resource_group_name"     { type = string }
variable "location"                { type = string }
variable "sku"                     { type = string; default = "Basic" }
variable "aks_kubelet_identity_id" { type = string }
variable "tags"                    { type = map(string); default = {} }
```

Create `terraform/modules/acr/outputs.tf`:

```hcl
output "acr_id"           { value = azurerm_container_registry.main.id }
output "acr_name"         { value = azurerm_container_registry.main.name }
output "login_server"     { value = azurerm_container_registry.main.login_server }
```

---

## Challenge 5 — Write the Key Vault module

**Goal:** Provision a Key Vault in RBAC mode with soft-delete and purge protection. Understand why purge protection is mandatory for Besu node keys.

Create `terraform/modules/keyvault/main.tf`:

```hcl
data "azurerm_client_config" "current" {}

resource "azurerm_key_vault" "main" {
  name                = "${var.project}-${var.environment}-kv"
  resource_group_name = var.resource_group_name
  location            = var.location
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  # RBAC mode — permissions managed via role assignments, not access policies
  # This is the modern approach; access policies are legacy
  enable_rbac_authorization = true

  # Soft-delete: deleted secrets are recoverable for 90 days
  # Mandatory: losing a validator key means the network loses a validator
  soft_delete_retention_days = 90

  # Purge protection: even admins cannot permanently delete during retention period
  # Required for compliance (SOC2, ISO27001) — prevents insider threats
  purge_protection_enabled = true

  network_acls {
    default_action = "Allow"   # tightened in Phase 11
    bypass         = "AzureServices"
  }

  tags = var.tags
}

# Grant the deploying identity admin rights to manage secrets
resource "azurerm_role_assignment" "deployer_kv_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}
```

Create `terraform/modules/keyvault/variables.tf`:

```hcl
variable "project"             { type = string }
variable "environment"         { type = string }
variable "resource_group_name" { type = string }
variable "location"            { type = string }
variable "tags"                { type = map(string); default = {} }
```

Create `terraform/modules/keyvault/outputs.tf`:

```hcl
output "key_vault_id"   { value = azurerm_key_vault.main.id }
output "key_vault_name" { value = azurerm_key_vault.main.name }
output "key_vault_uri"  { value = azurerm_key_vault.main.vault_uri }
```

---

## Challenge 6 — Wire the modules together in the dev environment

**Goal:** Create a `dev/` environment root that calls all four modules. This is the single entrypoint for provisioning the entire dev environment.

Create `terraform/environments/dev/backend.tf`:

```hcl
terraform {
  backend "azurerm" {
    resource_group_name  = "freshtrack-tfstate-rg"
    storage_account_name = "<your-state-sa-name>"     # from Challenge 1
    container_name       = "tfstate"
    key                  = "phase-1/dev/terraform.tfstate"
  }
}
```

Create `terraform/environments/dev/main.tf`:

```hcl
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.95"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy    = false  # never auto-purge Key Vault on destroy
      recover_soft_deleted_key_vaults = true
    }
  }
}

# ── Resource Group ────────────────────────────────────────────────────────────

resource "azurerm_resource_group" "main" {
  name     = "${var.project}-${var.environment}-rg"
  location = var.location
  tags     = local.tags
}

# ── Modules ───────────────────────────────────────────────────────────────────

module "vnet" {
  source              = "../../modules/vnet"
  project             = var.project
  environment         = var.environment
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
}

module "aks" {
  source              = "../../modules/aks"
  project             = var.project
  environment         = var.environment
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  aks_subnet_id       = module.vnet.aks_subnet_id
  node_count          = var.node_count
  node_vm_size        = var.node_vm_size
  tags                = local.tags
}

module "acr" {
  source                 = "../../modules/acr"
  project                = var.project
  environment            = var.environment
  resource_group_name    = azurerm_resource_group.main.name
  location               = var.location
  aks_kubelet_identity_id = module.aks.kubelet_identity_id
  tags                   = local.tags
}

module "keyvault" {
  source              = "../../modules/keyvault"
  project             = var.project
  environment         = var.environment
  resource_group_name = azurerm_resource_group.main.name
  location            = var.location
  tags                = local.tags
}

# ── Locals ────────────────────────────────────────────────────────────────────

locals {
  tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
    Phase       = "1"
  }
}
```

Create `terraform/environments/dev/variables.tf`:

```hcl
variable "project"      { type = string; default = "freshtrack" }
variable "environment"  { type = string; default = "dev" }
variable "location"     { type = string; default = "eastus" }
variable "node_count"   { type = number; default = 2 }
variable "node_vm_size" { type = string; default = "Standard_D2s_v3" }
```

Create `terraform/environments/dev/outputs.tf`:

```hcl
output "resource_group_name" { value = azurerm_resource_group.main.name }
output "aks_cluster_name"    { value = module.aks.cluster_name }
output "acr_login_server"    { value = module.acr.login_server }
output "key_vault_name"      { value = module.keyvault.key_vault_name }
output "key_vault_uri"       { value = module.keyvault.key_vault_uri }
```

---

## Challenge 7 — Apply and verify

**Goal:** Run `terraform apply` and confirm every resource appears in the Azure portal with the correct tags.

### Step 1: Initialise Terraform

```bash
cd phase-1-terraform/terraform/environments/dev

terraform init
```

Expected:

```
Initializing the backend...

Successfully configured the backend "azurerm"!

Initializing provider plugins...
- Finding hashicorp/azurerm versions matching "~> 3.95"...
- Installing hashicorp/azurerm v3.95.0...

Terraform has been successfully initialized!
```

### Step 2: Plan

```bash
terraform plan
```

Review the output. You should see exactly these resources to create:

```
+ azurerm_resource_group.main
+ module.vnet.azurerm_virtual_network.main
+ module.vnet.azurerm_subnet.aks
+ module.vnet.azurerm_subnet.private_endpoints
+ module.aks.azurerm_kubernetes_cluster.main
+ module.acr.azurerm_container_registry.main
+ module.acr.azurerm_role_assignment.aks_acr_pull
+ module.keyvault.azurerm_key_vault.main
+ module.keyvault.azurerm_role_assignment.deployer_kv_admin

Plan: 9 to add, 0 to change, 0 to destroy.
```

> **Before applying:** AKS provisioning takes 5–8 minutes. This is the longest step in Phase 1.

### Step 3: Apply

```bash
terraform apply -auto-approve
```

Expected final lines:

```
azurerm_kubernetes_cluster.main: Creation complete after 7m12s

Apply complete! Resources: 9 added, 0 changed, 0 destroyed.

Outputs:

resource_group_name = "freshtrack-dev-rg"
aks_cluster_name    = "freshtrack-dev-aks"
acr_login_server    = "freshtrackdevacr.azurecr.io"
key_vault_name      = "freshtrack-dev-kv"
key_vault_uri       = "https://freshtrack-dev-kv.vault.azure.net/"
```

### Step 4: Verify resources in the portal

```bash
az resource list \
  --resource-group freshtrack-dev-rg \
  --query '[].{Name:name, Type:type, Location:location}' \
  --output table
```

Expected:

```
Name                     Type                                    Location
-----------------------  --------------------------------------  ----------
freshtrack-dev-vnet      Microsoft.Network/virtualNetworks       eastus
freshtrack-dev-aks       Microsoft.ContainerService/...          eastus
freshtrackdevacr         Microsoft.ContainerRegistry/...         eastus
freshtrack-dev-kv        Microsoft.KeyVault/vaults               eastus
```

---

## Challenge 8 — Tag every resource and verify compliance

**Goal:** Confirm all resources are tagged with `Project`, `Environment`, `ManagedBy`, and `Phase`. Untagged resources are invisible to cost tracking.

### Step 1: Query tags across all resources

```bash
az resource list \
  --resource-group freshtrack-dev-rg \
  --query '[].{Name:name, Project:tags.Project, Environment:tags.Environment, Phase:tags.Phase}' \
  --output table
```

Expected — all rows should have values in every column:

```
Name                  Project      Environment  Phase
--------------------  -----------  -----------  -----
freshtrack-dev-vnet   freshtrack   dev          1
freshtrack-dev-aks    freshtrack   dev          1
freshtrackdevacr      freshtrack   dev          1
freshtrack-dev-kv     freshtrack   dev          1
```

### Step 2: Check the cost view

```bash
az consumption usage list \
  --start-date $(date -u -v-1d +%Y-%m-%d 2>/dev/null || date -u -d 'yesterday' +%Y-%m-%d) \
  --end-date $(date -u +%Y-%m-%d) \
  --query '[?tags.Project==`freshtrack`].{Resource:instanceName, Cost:pretaxCost}' \
  --output table
```

> Tags activated in Cost Explorer take 24 hours to appear. Check this again tomorrow.

---

## Challenge 9 — Connect kubectl and verify the cluster

**Goal:** Download the kubeconfig for the AKS cluster and confirm `kubectl get nodes` returns 2 Ready nodes.

### Step 1: Get credentials

```bash
AKS_NAME=$(terraform output -raw aks_cluster_name)
RG=$(terraform output -raw resource_group_name)

az aks get-credentials \
  --name "$AKS_NAME" \
  --resource-group "$RG" \
  --overwrite-existing

kubectl config current-context
```

Expected:

```
freshtrack-dev-aks
```

### Step 2: Verify nodes

```bash
kubectl get nodes -o wide
```

Expected — 2 nodes in `Ready` state:

```
NAME                    STATUS   ROLES    AGE   VERSION   INTERNAL-IP   OS-IMAGE
aks-system-12345678-0   Ready    agent    3m    v1.29.x   10.0.1.4      Ubuntu 22.04
aks-system-12345678-1   Ready    agent    3m    v1.29.x   10.0.1.5      Ubuntu 22.04
```

### Step 3: Verify the system namespace is healthy

```bash
kubectl get pods -n kube-system
```

All pods should be `Running` or `Completed`. If any are `Pending` or `CrashLoopBackOff`, the cluster has not finished initialising — wait 2 minutes and retry.

### Step 4: Verify ACR pull works

Push a test image to ACR and pull it from within the cluster to confirm the role assignment is working:

```bash
ACR=$(terraform output -raw acr_login_server)

# Push a small test image
az acr import \
  --name $(terraform output -raw acr_login_server | cut -d. -f1) \
  --source docker.io/library/alpine:latest \
  --image alpine:latest

# Run a pod that pulls from ACR — if AcrPull role is correct, it will start
kubectl run acr-test \
  --image="${ACR}/alpine:latest" \
  --restart=Never \
  --command -- sh -c "echo 'ACR pull successful' && sleep 5"

kubectl get pod acr-test --watch
```

Expected:

```
NAME       READY   STATUS              RESTARTS   AGE
acr-test   0/1     ContainerCreating   0          2s
acr-test   1/1     Running             0          5s
```

```bash
kubectl logs acr-test    # → ACR pull successful
kubectl delete pod acr-test
```

---

## Challenge 10 — Destroy and rebuild to verify idempotence

**Goal:** Run `terraform destroy`, then `terraform apply` again. Confirm the environment is identical to the first run. This proves the infrastructure is fully codified.

### Step 1: Destroy

```bash
terraform destroy -auto-approve
```

Expected final line:

```
Destroy complete! Resources: 9 destroyed.
```

Verify the resource group is gone:

```bash
az group show --name freshtrack-dev-rg 2>&1 | grep -i "not found\|ResourceGroupNotFound"
```

### Step 2: Rebuild

```bash
terraform apply -auto-approve
```

The second apply should produce exactly the same outputs as the first. Verify:

```bash
kubectl get nodes
az resource list --resource-group freshtrack-dev-rg --query '[].name' --output table
```

### Step 3: Understand the cost implication

```bash
echo "AKS nodes ($2 × Standard_D2s_v3):  ~\$0.096/hour × 2 = ~\$0.19/hour"
echo "Key Vault (operations):              ~\$0.00/hour"
echo "ACR (Basic):                         ~\$0.007/hour"
echo ""
echo "Total while running:  ~\$0.21/hour = ~\$5.10/day"
echo ""
echo "Stop the cluster when not working:"
echo "  az aks stop --name freshtrack-dev-aks --resource-group freshtrack-dev-rg"
echo ""
echo "Resume:"
echo "  az aks start --name freshtrack-dev-aks --resource-group freshtrack-dev-rg"
```

> **AKS stop vs terraform destroy:** `az aks stop` pauses the node pool billing but keeps the cluster configuration. Use it between sessions. Use `terraform destroy` only at the end of a phase. Destroying re-provisions AKS from scratch (7 minutes); stopping/starting takes 3 minutes.

---

## Architecture summary

```
What you built in Phase 1:

✓ Remote Terraform state in Azure Storage with versioning
✓ Resource group tagging all resources for cost attribution
✓ VNet with separate AKS and private-endpoint subnets
✓ AKS cluster with system-assigned identity (no stored credentials)
✓ ACR with AcrPull role assignment (no admin password)
✓ Key Vault in RBAC mode with soft-delete and purge protection
✓ Destroy + rebuild confirmed idempotent in under 10 minutes
```

| File | Purpose |
|---|---|
| `terraform/modules/vnet/` | Reusable VNet + subnet module |
| `terraform/modules/aks/` | Reusable AKS cluster module |
| `terraform/modules/acr/` | Reusable ACR + role assignment module |
| `terraform/modules/keyvault/` | Reusable Key Vault module |
| `terraform/environments/dev/` | Dev environment root — calls all modules |
| `terraform/environments/dev/backend.tf` | Points Terraform state at Azure Storage |

---

## Cost breakdown

| Resource | SKU | $/hour | $/day |
|---|---|---|---|
| AKS node × 2 | Standard_D2s_v3 | $0.096 each | $4.61 |
| Azure Key Vault | Standard | — | ~$0.03 |
| Azure Container Registry | Basic | — | $0.17 |
| VNet / Subnets | — | $0 | $0 |
| **Total** | | | **~$5.10/day** |

```bash
# Stop AKS between sessions — saves ~$4.61/day
az aks stop --name freshtrack-dev-aks --resource-group freshtrack-dev-rg

# Destroy everything at end of phase
cd phase-1-terraform/terraform/environments/dev
terraform destroy -auto-approve
```

---

[Back to main README](../README.md) | [Next: Phase 2 — Besu Network on AKS](../phase-2-besu-aks/README.md)
