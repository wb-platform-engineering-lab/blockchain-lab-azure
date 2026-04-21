output "cluster_id"          { value = azurerm_kubernetes_cluster.main.id }
output "cluster_name"        { value = azurerm_kubernetes_cluster.main.name }
output "kubelet_identity_id" { value = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id }
output "cluster_identity_id" { value = azurerm_kubernetes_cluster.main.identity[0].principal_id }
output "kube_config" {
  value     = azurerm_kubernetes_cluster.main.kube_config_raw
  sensitive = true
}
