output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "app_url" {
  description = "Публічний HTTPS URL застосунку"
  value       = "https://${azurerm_function_app_flex_consumption.api.default_hostname}"
}

output "mysql_fqdn" {
  value = azurerm_mysql_flexible_server.db.fqdn
}
