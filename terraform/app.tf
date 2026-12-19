# Приватний реєстр образів
resource "azurerm_container_registry" "acr" {
  name                = "acr${var.project_name}${local.suffix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Basic"
  admin_enabled       = false
}

# Роль застосунку: лише читання образів
resource "azurerm_user_assigned_identity" "app" {
  name                = "id-app"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
}

resource "azurerm_role_assignment" "app_pull" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.app.principal_id
  principal_type       = "ServicePrincipal"
}

# Перший образ: без нього сервіс не створити з порожнього акаунта.
# Наступні версії збирає і публікує GitHub Actions.
resource "null_resource" "first_image" {
  triggers = { acr = azurerm_container_registry.acr.id }

  provisioner "local-exec" {
    working_dir = "${path.module}/.."
    command     = <<-EOT
      set -e
      az acr login --name ${azurerm_container_registry.acr.name}
      docker build --platform linux/amd64 -t ${azurerm_container_registry.acr.login_server}/api:bootstrap .
      docker push ${azurerm_container_registry.acr.login_server}/api:bootstrap
    EOT
  }
}

resource "azurerm_log_analytics_workspace" "logs" {
  name                = "log-${var.project_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
}

# Середовище без публічної адреси: вхід лише з VNet
resource "azurerm_container_app_environment" "env" {
  name                               = "cae-${var.project_name}"
  resource_group_name                = azurerm_resource_group.main.name
  location                           = azurerm_resource_group.main.location
  infrastructure_subnet_id           = azurerm_subnet.apps.id
  infrastructure_resource_group_name = "rg-${var.project_name}-${local.suffix}-cae"
  internal_load_balancer_enabled     = true
  logs_destination                   = "log-analytics"
  log_analytics_workspace_id         = azurerm_log_analytics_workspace.logs.id

  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }

  depends_on = [azurerm_subnet_network_security_group_association.apps]
}

resource "azurerm_container_app" "api" {
  name                         = "api"
  resource_group_name          = azurerm_resource_group.main.name
  container_app_environment_id = azurerm_container_app_environment.env.id
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.app.id]
  }

  registry {
    server   = azurerm_container_registry.acr.login_server
    identity = azurerm_user_assigned_identity.app.id
  }

  secret {
    name  = "mysql-password"
    value = random_password.db.result
  }

  ingress {
    external_enabled = true # видимий у межах VNet: саме середовище внутрішнє
    target_port      = 5000
    transport        = "http"

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas                = var.min_replicas
    max_replicas                = var.max_replicas
    cooldown_period_in_seconds  = 300
    polling_interval_in_seconds = 30

    custom_scale_rule {
      name             = "cpu"
      custom_rule_type = "cpu"
      metadata = {
        type  = "Utilization"
        value = tostring(var.cpu_target_percent)
      }
    }

    container {
      name   = "api"
      image  = "${azurerm_container_registry.acr.login_server}/api:bootstrap"
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "MYSQL_HOST"
        value = azurerm_mysql_flexible_server.db.fqdn
      }
      env {
        name  = "MYSQL_PORT"
        value = "3306"
      }
      env {
        name  = "MYSQL_USER"
        value = var.db_admin_user
      }
      env {
        name        = "MYSQL_PASSWORD"
        secret_name = "mysql-password"
      }
      env {
        name  = "MYSQL_DB"
        value = azurerm_mysql_flexible_database.app.name
      }
      env {
        name  = "MYSQL_SSL"
        value = "true"
      }
      env {
        name  = "CACHE_ENABLED"
        value = tostring(var.cache_enabled)
      }

      liveness_probe {
        transport = "HTTP"
        path      = "/"
        port      = 5000

        timeout                 = 5
        failure_count_threshold = 6
      }

      readiness_probe {
        transport = "HTTP"
        path      = "/health"
        port      = 5000

        # Під навантаженням відповідь повільніша: не вилучати екземпляр одразу
        timeout                 = 5
        failure_count_threshold = 6
      }
    }
  }

  # Версію образу змінює GitHub Actions, Terraform її не відкочує
  lifecycle {
    ignore_changes = [template[0].container[0].image]
  }

  depends_on = [null_resource.first_image, azurerm_role_assignment.app_pull]
}
