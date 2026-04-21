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
