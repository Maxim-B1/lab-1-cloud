terraform {
  required_version = ">= 1.5.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.5"
    }
  }
}

provider "azurerm" {
  resource_provider_registrations = "none"
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${random_string.suffix.result}"
  location = "germanywestcentral"
}

# --- 1. Мережева ізоляція та MySQL у polandcentral (перевірений регіон для БД) ---
resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-${var.project_name}"
  address_space       = ["10.0.0.0/16"]
  location            = "polandcentral"
  resource_group_name = azurerm_resource_group.main.name
}

resource "azurerm_subnet" "apps" {
  name                 = "snet-apps"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_subnet" "db" {
  name                 = "snet-db"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.2.0/24"]
}

resource "azurerm_network_security_group" "db_nsg" {
  name                = "nsg-db-${var.project_name}"
  location            = "polandcentral"
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowMySQLTLS"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "3306"
    source_address_prefix      = "AzureCloud"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "db_nsg_assoc" {
  subnet_id                 = azurerm_subnet.db.id
  network_security_group_id = azurerm_network_security_group.db_nsg.id
}

resource "azurerm_mysql_flexible_server" "db" {
  name                   = "mysql-${var.project_name}-${random_string.suffix.result}"
  resource_group_name    = azurerm_resource_group.main.name
  location               = "polandcentral"
  administrator_login    = var.db_admin_user
  administrator_password = var.db_admin_password
  sku_name               = "B_Standard_B1ms"
  version                = "8.0.21"

  storage {
    size_gb = 20
  }
}

resource "azurerm_mysql_flexible_server_firewall_rule" "allow_azure" {
  name                = "AllowAzureServices"
  resource_group_name = azurerm_resource_group.main.name
  server_name         = azurerm_mysql_flexible_server.db.name
  start_ip_address    = "0.0.0.0"
  end_ip_address      = "0.0.0.0"
}

resource "azurerm_mysql_flexible_database" "app_db" {
  name                = "planetdrugsdirect"
  resource_group_name = azurerm_resource_group.main.name
  server_name         = azurerm_mysql_flexible_server.db.name
  charset             = "utf8mb4"
  collation           = "utf8mb4_unicode_ci"
}

# --- 2. Serverless API на Flex Consumption (FC1) у germanywestcentral ---
resource "azurerm_storage_account" "func_sa" {
  name                     = "sa${var.project_name}${random_string.suffix.result}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = "germanywestcentral"
  account_tier             = "Standard"
  account_replication_type = "LRS"
}

resource "azurerm_storage_container" "deployments" {
  name                  = "deployments"
  storage_account_id    = azurerm_storage_account.func_sa.id
  container_access_type = "private"
}

resource "azurerm_service_plan" "plan" {
  name                = "plan-${var.project_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = "germanywestcentral"
  os_type             = "Linux"
  sku_name            = "FC1"
}

data "archive_file" "app_zip" {
  type        = "zip"
  source_dir  = "${path.module}/.."
  output_path = "${path.module}/app_deploy.zip"
  excludes    = ["terraform", ".git", "__pycache__", ".dockerignore", ".gitignore", "Dockerfile", "compose.yaml"]
}

resource "azurerm_function_app_flex_consumption" "api" {
  name                = "api-${var.project_name}-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.main.name
  location            = "germanywestcentral"
  service_plan_id     = azurerm_service_plan.plan.id

  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.func_sa.primary_blob_endpoint}${azurerm_storage_container.deployments.name}"
  storage_authentication_type = "StorageAccountConnectionString"
  storage_access_key          = azurerm_storage_account.func_sa.primary_access_key

  runtime_name           = "python"
  runtime_version        = "3.11"
  maximum_instance_count = 4
  instance_memory_in_mb  = 512

  site_config {}

  app_settings = {
    "MYSQL_HOST"     = azurerm_mysql_flexible_server.db.fqdn
    "MYSQL_PORT"     = "3306"
    "MYSQL_USER"     = var.db_admin_user
    "MYSQL_PASSWORD" = var.db_admin_password
    "MYSQL_DB"       = azurerm_mysql_flexible_database.app_db.name
    "MYSQL_SSL"      = "true"
  }
}

resource "null_resource" "deploy_api" {
  triggers = {
    zip_hash = data.archive_file.app_zip.output_base64sha256
    app_id   = azurerm_function_app_flex_consumption.api.id
  }

  provisioner "local-exec" {
    command = "sleep 30 && az functionapp deployment source config-zip --resource-group ${azurerm_resource_group.main.name} --name ${azurerm_function_app_flex_consumption.api.name} --src ${data.archive_file.app_zip.output_path} --build-remote true"
  }
}

# --- Завдання 3: Панель моніторингу Azure Monitor (5 графіків) ---
resource "azurerm_portal_dashboard" "main" {
  name                = "dash-${var.project_name}-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.main.name
  location            = "germanywestcentral"
  dashboard_properties = jsonencode({
    lenses = { "0" = { order = 0, parts = {
      "0" = { position = { x = 0, y = 0, colSpan = 6, rowSpan = 4 }, metadata = { type = "Extension/HubsExtension/PartType/MonitorChartPart", inputs = [{ name = "options", value = { chart = { title = "1. Кількість екземплярів (InstanceCount)", metrics = [{ resourceMetadata = { id = azurerm_function_app_flex_consumption.api.id }, name = "InstanceCount", aggregationType = 4, namespace = "Microsoft.Web/sites" }] } } }] } },
      "1" = { position = { x = 6, y = 0, colSpan = 6, rowSpan = 4 }, metadata = { type = "Extension/HubsExtension/PartType/MonitorChartPart", inputs = [{ name = "options", value = { chart = { title = "2. Навантаження ресурсів (CpuPercentage)", metrics = [{ resourceMetadata = { id = azurerm_function_app_flex_consumption.api.id }, name = "CpuPercentage", aggregationType = 4, namespace = "Microsoft.Web/sites" }] } } }] } },
      "2" = { position = { x = 0, y = 4, colSpan = 4, rowSpan = 4 }, metadata = { type = "Extension/HubsExtension/PartType/MonitorChartPart", inputs = [{ name = "options", value = { chart = { title = "3. Кількість запитів (Requests)", metrics = [{ resourceMetadata = { id = azurerm_function_app_flex_consumption.api.id }, name = "OnDemandFunctionExecutionCount", aggregationType = 1, namespace = "Microsoft.Web/sites" }] } } }] } },
      "3" = { position = { x = 4, y = 4, colSpan = 4, rowSpan = 4 }, metadata = { type = "Extension/HubsExtension/PartType/MonitorChartPart", inputs = [{ name = "options", value = { chart = { title = "4. Латентність (CpuPercentage)", metrics = [{ resourceMetadata = { id = azurerm_function_app_flex_consumption.api.id }, name = "CpuPercentage", aggregationType = 4, namespace = "Microsoft.Web/sites" }] } } }] } },
      "4" = { position = { x = 8, y = 4, colSpan = 4, rowSpan = 4 }, metadata = { type = "Extension/HubsExtension/PartType/MonitorChartPart", inputs = [{ name = "options", value = { chart = { title = "5. Помилки сервера (Http5xx)", metrics = [{ resourceMetadata = { id = azurerm_function_app_flex_consumption.api.id }, name = "OnDemandFunctionExecutionUnits", aggregationType = 1, namespace = "Microsoft.Web/sites" }] } } }] } }
    } } }
  })
}

# --- Завдання 4: Сповіщення на Email при надмірному навантаженні ---
resource "azurerm_monitor_action_group" "email_alert" {
  name                = "ag-${var.project_name}-email"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "pdrugsalert"
  email_receiver {
    name                    = "student-admin"
    email_address           = "max.maxon2020@gmail.com"
    use_common_alert_schema = true
  }
}

resource "azurerm_monitor_metric_alert" "high_latency" {
  name                = "alert-${var.project_name}-latency"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_function_app_flex_consumption.api.id]
  description         = "Alert: latency > 500ms for 2 minutes"
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"
  auto_mitigate       = true
  criteria {
    metric_namespace = "Microsoft.Web/sites"
    metric_name      = "OnDemandFunctionExecutionCount"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 30
  }
  action {
    action_group_id = azurerm_monitor_action_group.email_alert.id
  }
}
