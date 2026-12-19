resource "azurerm_monitor_diagnostic_setting" "gateway" {
  name                           = "gateway-logs"
  target_resource_id             = azurerm_application_gateway.gateway.id
  log_analytics_workspace_id     = azurerm_log_analytics_workspace.logs.id
  log_analytics_destination_type = "Dedicated"

  enabled_log {
    category = "ApplicationGatewayAccessLog"
  }
}

resource "azurerm_monitor_action_group" "email" {
  name                = "ag-email"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "pdrugs"

  email_receiver {
    name                    = "student"
    email_address           = var.alert_email
    use_common_alert_schema = true
  }
}

# Тривога: досягнуто максимальної кількості екземплярів
resource "azurerm_monitor_metric_alert" "max_replicas" {
  name                = "alert-max-replicas"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_container_app.api.id]
  description         = "Кількість екземплярів досягла максимуму (${var.max_replicas})"
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT1M"
  auto_mitigate       = true

  criteria {
    metric_namespace = "Microsoft.App/containerapps"
    metric_name      = "Replicas"
    aggregation      = "Maximum"
    operator         = "GreaterThanOrEqual"
    threshold        = var.max_replicas
  }

  action {
    action_group_id = azurerm_monitor_action_group.email.id
  }
}

resource "azurerm_consumption_budget_subscription" "budget" {
  name            = "budget-${var.project_name}"
  subscription_id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  amount          = var.budget_amount
  time_grain      = "Monthly"

  time_period {
    start_date = "2026-12-01T00:00:00Z"
  }

  notification {
    operator       = "GreaterThanOrEqualTo"
    threshold      = 50
    contact_emails = [var.alert_email]
  }

  notification {
    operator       = "GreaterThanOrEqualTo"
    threshold      = 90
    contact_emails = [var.alert_email]
  }
}

locals {
  app_metric = { resourceMetadata = { id = azurerm_container_app.api.id }, namespace = "microsoft.app/containerapps" }
  # aggregationType: 1 — сума, 3 — максимум, 4 — середнє
  charts = [
    { title = "1. Кількість екземплярів", metrics = [merge(local.app_metric, { name = "Replicas", aggregationType = 3 })] },
    { title = "2. Завантаження процесора, %", metrics = [merge(local.app_metric, { name = "CpuPercentage", aggregationType = 4 })] },
    { title = "3. Запити за хвилину", metrics = [merge(local.app_metric, { name = "Requests", aggregationType = 1 })] },
  ]
  p95_query = <<-KQL
    AGWAccessLogs
    | summarize p95_ms = percentile(TimeTaken * 1000, 95) by bin(TimeGenerated, 1m)
    | render timechart
  KQL
}

resource "azurerm_portal_dashboard" "main" {
  name                = "dash-${var.project_name}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = { "hidden-title" = "PlanetDrugs: навантаження і масштабування" }

  dashboard_properties = jsonencode({
    lenses = { "0" = { order = 0, parts = merge(
      { for i, c in local.charts : tostring(i) => {
        position = { x = (i % 2) * 8, y = floor(i / 2) * 4, colSpan = 8, rowSpan = 4 }
        metadata = {
          type = "Extension/HubsExtension/PartType/MonitorChartPart"
          inputs = [{ name = "options", value = { chart = {
            title         = c.title, metrics = c.metrics
            timespan      = { relative = { duration = 3600000 }, grain = 2 }
            visualization = { chartType = 2 }
          } } }]
        }
      } },
      {
        "3" = {
          position = { x = 8, y = 4, colSpan = 8, rowSpan = 4 }
          metadata = {
            type = "Extension/Microsoft_OperationsManagementSuite_Workspace/PartType/LogsDashboardPart"
            inputs = [
              { name = "Scope", value = { resourceIds = [azurerm_log_analytics_workspace.logs.id] } },
              { name = "Query", value = local.p95_query },
              { name = "TimeRange", value = "PT1H" },
              { name = "PartTitle", value = "4. Латентність p95, мс" },
              { name = "PartSubTitle", value = "Application Gateway" },
              { name = "ControlType", value = "FrameControlChart" },
              { name = "SpecificChart", value = "Line" },
              { name = "Version", value = "2.0" },
              { name = "Dimensions", value = { xAxis = { name = "TimeGenerated", type = "datetime" }, yAxis = [{ name = "p95_ms", type = "real" }], splitBy = [], aggregation = "Sum" } },
              { name = "resourceTypeMode", isOptional = true },
              { name = "ComponentId", isOptional = true },
              { name = "DashboardId", isOptional = true },
              { name = "DraftRequestParameters", isOptional = true },
              { name = "LegendOptions", isOptional = true },
              { name = "IsQueryContainTimeRange", value = false, isOptional = true },
            ]
            settings = {}
          }
        }
        "4" = {
          position = { x = 0, y = 8, colSpan = 16, rowSpan = 4 }
          metadata = {
            type = "Extension/HubsExtension/PartType/MonitorChartPart"
            inputs = [{ name = "options", value = { chart = {
              title            = "5. Відповіді 5xx"
              metrics          = [merge(local.app_metric, { name = "Requests", aggregationType = 1 })]
              filterCollection = { filters = [{ key = "statusCodeCategory", operator = 0, values = ["5xx"] }] }
              timespan         = { relative = { duration = 3600000 }, grain = 2 }
              visualization    = { chartType = 2 }
            } } }]
          }
        }
      }
    ) } }
  })
}
