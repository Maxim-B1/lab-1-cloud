# Доступ GitHub Actions до Azure через OIDC: жодних збережених ключів
resource "azurerm_user_assigned_identity" "github" {
  name                = "id-github-deploy"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
}

# Довіра лише до гілки main цього репозиторію. GitHub має два формати subject:
# з назвами та з незмінними числовими id, тому описано обидва.
resource "azurerm_federated_identity_credential" "main" {
  name                = "github-main"
  resource_group_name = azurerm_resource_group.main.name
  parent_id           = azurerm_user_assigned_identity.github.id
  issuer              = "https://token.actions.githubusercontent.com"
  audience            = ["api://AzureADTokenExchange"]
  subject             = "repo:${var.github_owner}/${var.github_repo}:ref:refs/heads/main"
}

resource "azurerm_federated_identity_credential" "main_ids" {
  name                = "github-main-ids"
  resource_group_name = azurerm_resource_group.main.name
  parent_id           = azurerm_user_assigned_identity.github.id
  issuer              = "https://token.actions.githubusercontent.com"
  audience            = ["api://AzureADTokenExchange"]
  subject             = "repo:${var.github_owner}@${var.github_owner_id}/${var.github_repo}@${var.github_repo_id}:ref:refs/heads/main"
  depends_on          = [azurerm_federated_identity_credential.main]
}

resource "azurerm_role_assignment" "github_push" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPush"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "github_deploy" {
  scope                = azurerm_resource_group.main.id
  role_definition_name = "Container Apps Contributor"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}

# Оновлення застосунку вимагає права призначати йому його ж роль читання образів
resource "azurerm_role_assignment" "github_identity" {
  scope                = azurerm_user_assigned_identity.app.id
  role_definition_name = "Managed Identity Operator"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}

# Несекретні параметри для workflow
resource "local_file" "deploy_env" {
  filename        = "${path.module}/../.github/deploy.env"
  file_permission = "0644"
  content         = <<-EOT
    AZURE_CLIENT_ID=${azurerm_user_assigned_identity.github.client_id}
    AZURE_TENANT_ID=${data.azurerm_client_config.current.tenant_id}
    AZURE_SUBSCRIPTION_ID=${data.azurerm_client_config.current.subscription_id}
    RESOURCE_GROUP=${azurerm_resource_group.main.name}
    ACR_NAME=${azurerm_container_registry.acr.name}
    APP_NAME=${azurerm_container_app.api.name}
    APP_URL=http://${azurerm_public_ip.gateway.fqdn}
  EOT
}
