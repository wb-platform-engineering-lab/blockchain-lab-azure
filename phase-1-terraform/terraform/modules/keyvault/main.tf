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
