output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "app_url" {
  description = "Публічна адреса (Application Gateway)"
  value       = "http://${azurerm_public_ip.gateway.fqdn}"
}

output "acr_login_server" {
  value = azurerm_container_registry.acr.login_server
}

output "mysql_fqdn" {
  description = "Приватна адреса бази, доступна лише з VNet"
  value       = azurerm_mysql_flexible_server.db.fqdn
}
