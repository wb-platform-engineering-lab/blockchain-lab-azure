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
  source                  = "../../modules/acr"
  project                 = var.project
  environment             = var.environment
  resource_group_name     = azurerm_resource_group.main.name
  location                = var.location
  aks_kubelet_identity_id = module.aks.kubelet_identity_id
  tags                    = local.tags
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
