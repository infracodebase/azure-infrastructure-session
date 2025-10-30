# Security and Monitoring Components
# Following Azure Well-Architected Framework Security and Operational Excellence pillars

# Log Analytics Workspace (zone resilient)
resource "azurerm_log_analytics_workspace" "main" {
  name                = "${local.naming_prefix}-law"
  location            = azurerm_resource_group.spoke.location
  resource_group_name = azurerm_resource_group.spoke.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

# Application Insights for application monitoring
resource "azurerm_application_insights" "main" {
  name                = "${local.naming_prefix}-appi"
  location            = azurerm_resource_group.spoke.location
  resource_group_name = azurerm_resource_group.spoke.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = local.common_tags
}

# Azure Key Vault (zone resilient)
resource "azurerm_key_vault" "main" {
  name                = "${local.naming_prefix}-kv-${random_string.suffix.result}"
  location            = azurerm_resource_group.spoke.location
  resource_group_name = azurerm_resource_group.spoke.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = var.key_vault_sku
  tags                = local.common_tags

  # Enable advanced features
  enable_rbac_authorization       = false
  enabled_for_deployment         = true
  enabled_for_disk_encryption    = true
  enabled_for_template_deployment = true
  purge_protection_enabled       = true
  soft_delete_retention_days     = 90

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"

    # Allow access from spoke subnets
    virtual_network_subnet_ids = [
      azurerm_subnet.frontend.id,
      azurerm_subnet.backend.id,
      azurerm_subnet.private_endpoints.id
    ]
  }
}

# Key Vault access policy for the current user/service principal
resource "azurerm_key_vault_access_policy" "current" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id

  certificate_permissions = [
    "Backup", "Create", "Delete", "DeleteIssuers", "Get", "GetIssuers",
    "Import", "List", "ListIssuers", "ManageContacts", "ManageIssuers",
    "Purge", "Recover", "Restore", "SetIssuers", "Update"
  ]

  key_permissions = [
    "Backup", "Create", "Decrypt", "Delete", "Encrypt", "Get",
    "Import", "List", "Purge", "Recover", "Restore", "Sign",
    "UnwrapKey", "Update", "Verify", "WrapKey"
  ]

  secret_permissions = [
    "Backup", "Delete", "Get", "List", "Purge", "Recover", "Restore", "Set"
  ]
}

# Store SSH private key in Key Vault
resource "azurerm_key_vault_secret" "vm_ssh_private_key" {
  name         = "vm-ssh-private-key"
  value        = tls_private_key.vm_ssh.private_key_pem
  key_vault_id = azurerm_key_vault.main.id
  tags         = local.common_tags

  depends_on = [azurerm_key_vault_access_policy.current]
}

# Private Endpoint for Key Vault (if enabled)
resource "azurerm_private_endpoint" "key_vault" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "${local.naming_prefix}-kv-pe"
  location            = azurerm_resource_group.spoke.location
  resource_group_name = azurerm_resource_group.spoke.name
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = local.common_tags

  private_service_connection {
    name                           = "${local.naming_prefix}-kv-psc"
    private_connection_resource_id = azurerm_key_vault.main.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.main["privatelink.vaultcore.azure.net"].id]
  }
}

# Storage Account for diagnostics and logs
resource "azurerm_storage_account" "diagnostics" {
  name                            = "${replace(local.naming_prefix, "-", "")}diag${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.spoke.name
  location                        = azurerm_resource_group.spoke.location
  account_tier                    = "Standard"
  account_replication_type        = "ZRS" # Zone-redundant storage
  account_kind                    = "StorageV2"
  access_tier                     = "Hot"
  enable_https_traffic_only       = true
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.common_tags

  # Advanced threat protection
  blob_properties {
    versioning_enabled       = true
    change_feed_enabled      = true
    delete_retention_policy {
      days = 30
    }
    container_delete_retention_policy {
      days = 30
    }
  }

  # Network rules
  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices"]

    virtual_network_subnet_ids = [
      azurerm_subnet.frontend.id,
      azurerm_subnet.backend.id,
      azurerm_subnet.private_endpoints.id
    ]
  }
}

# Private Endpoint for Storage Account (if enabled)
resource "azurerm_private_endpoint" "storage" {
  count               = var.enable_private_endpoints ? 1 : 0
  name                = "${local.naming_prefix}-storage-pe"
  location            = azurerm_resource_group.spoke.location
  resource_group_name = azurerm_resource_group.spoke.name
  subnet_id           = azurerm_subnet.private_endpoints.id
  tags                = local.common_tags

  private_service_connection {
    name                           = "${local.naming_prefix}-storage-psc"
    private_connection_resource_id = azurerm_storage_account.diagnostics.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.main["privatelink.blob.core.windows.net"].id]
  }
}

# Data Collection Rule for VM monitoring
resource "azurerm_monitor_data_collection_rule" "vm_monitoring" {
  name                = "${local.naming_prefix}-vm-dcr"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  tags                = local.common_tags

  destinations {
    log_analytics {
      workspace_resource_id = azurerm_log_analytics_workspace.main.id
      name                  = "destination-log"
    }
  }

  data_flow {
    streams      = ["Microsoft-Syslog", "Microsoft-Perf"]
    destinations = ["destination-log"]
  }

  data_sources {
    syslog {
      facility_names = ["*"]
      log_levels     = ["Debug", "Info", "Notice", "Warning", "Error", "Critical", "Alert", "Emergency"]
      name           = "datasource-syslog"
    }

    performance_counter {
      streams                       = ["Microsoft-Perf"]
      sampling_frequency_in_seconds = 60
      counter_specifiers = [
        "\\Processor Information(_Total)\\% Processor Time",
        "\\Processor Information(_Total)\\% Privileged Time",
        "\\Processor Information(_Total)\\% User Time",
        "\\Processor Information(_Total)\\Processor Frequency",
        "\\System\\Processes",
        "\\Process(_Total)\\Thread Count",
        "\\Process(_Total)\\Handle Count",
        "\\System\\System Up Time",
        "\\System\\Context Switches/sec",
        "\\System\\Processor Queue Length",
        "\\Memory\\Available MBytes",
        "\\Memory\\% Committed Bytes In Use",
        "\\Memory\\Cache Faults/sec",
        "\\Memory\\Cache Pages/sec",
        "\\Memory\\Demand Zero Faults/sec",
        "\\Memory\\Page Faults/sec",
        "\\Memory\\Pages/sec",
        "\\Memory\\Transition Faults/sec",
        "\\Memory\\Pool Nonpaged Bytes",
        "\\Memory\\Pool Paged Bytes",
        "\\Process(_Total)\\Working Set",
        "\\Process(_Total)\\Working Set - Private"
      ]
      name = "datasource-perfcounter"
    }
  }
}

# Diagnostic Settings for various resources

# Application Gateway Diagnostics
resource "azurerm_monitor_diagnostic_setting" "app_gateway" {
  name                       = "${local.naming_prefix}-appgw-diag"
  target_resource_id         = azurerm_application_gateway.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  storage_account_id         = azurerm_storage_account.diagnostics.id

  enabled_log {
    category = "ApplicationGatewayAccessLog"
  }

  enabled_log {
    category = "ApplicationGatewayPerformanceLog"
  }

  enabled_log {
    category = "ApplicationGatewayFirewallLog"
  }

  metric {
    category = "AllMetrics"
  }
}

# Load Balancer Diagnostics
resource "azurerm_monitor_diagnostic_setting" "load_balancer" {
  name                       = "${local.naming_prefix}-lb-diag"
  target_resource_id         = azurerm_lb.internal.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  storage_account_id         = azurerm_storage_account.diagnostics.id

  enabled_log {
    category = "LoadBalancerAlertEvent"
  }

  enabled_log {
    category = "LoadBalancerProbeHealthStatus"
  }

  metric {
    category = "AllMetrics"
  }
}

# Network Security Group Diagnostics
resource "azurerm_monitor_diagnostic_setting" "frontend_nsg" {
  name                       = "${local.naming_prefix}-frontend-nsg-diag"
  target_resource_id         = azurerm_network_security_group.frontend.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  storage_account_id         = azurerm_storage_account.diagnostics.id

  enabled_log {
    category = "NetworkSecurityGroupEvent"
  }

  enabled_log {
    category = "NetworkSecurityGroupRuleCounter"
  }
}

resource "azurerm_monitor_diagnostic_setting" "backend_nsg" {
  name                       = "${local.naming_prefix}-backend-nsg-diag"
  target_resource_id         = azurerm_network_security_group.backend.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  storage_account_id         = azurerm_storage_account.diagnostics.id

  enabled_log {
    category = "NetworkSecurityGroupEvent"
  }

  enabled_log {
    category = "NetworkSecurityGroupRuleCounter"
  }
}

# Key Vault Diagnostics
resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  name                       = "${local.naming_prefix}-kv-diag"
  target_resource_id         = azurerm_key_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  storage_account_id         = azurerm_storage_account.diagnostics.id

  enabled_log {
    category = "AuditEvent"
  }

  metric {
    category = "AllMetrics"
  }
}

# Azure Firewall Diagnostics
resource "azurerm_monitor_diagnostic_setting" "firewall" {
  name                       = "${local.naming_prefix}-fw-diag"
  target_resource_id         = azurerm_firewall.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  storage_account_id         = azurerm_storage_account.diagnostics.id

  enabled_log {
    category = "AzureFirewallApplicationRule"
  }

  enabled_log {
    category = "AzureFirewallNetworkRule"
  }

  enabled_log {
    category = "AzureFirewallDnsProxy"
  }

  metric {
    category = "AllMetrics"
  }
}

# Security Center (Defender for Cloud) - if enabled
resource "azurerm_security_center_subscription_pricing" "vm" {
  count         = var.enable_defender_for_cloud ? 1 : 0
  tier          = "Standard"
  resource_type = "VirtualMachines"
}

resource "azurerm_security_center_subscription_pricing" "app_services" {
  count         = var.enable_defender_for_cloud ? 1 : 0
  tier          = "Standard"
  resource_type = "AppServices"
}

resource "azurerm_security_center_subscription_pricing" "storage" {
  count         = var.enable_defender_for_cloud ? 1 : 0
  tier          = "Standard"
  resource_type = "StorageAccounts"
}

resource "azurerm_security_center_subscription_pricing" "key_vault" {
  count         = var.enable_defender_for_cloud ? 1 : 0
  tier          = "Standard"
  resource_type = "KeyVaults"
}

# Action Groups for alerting
resource "azurerm_monitor_action_group" "main" {
  name                = "${local.naming_prefix}-alerts"
  resource_group_name = azurerm_resource_group.spoke.name
  short_name          = "azlzalerts"
  tags                = local.common_tags

  # You can add email, SMS, webhook, etc. notifications here
  # email_receiver {
  #   name          = "admin-email"
  #   email_address = "admin@example.com"
  # }
}

# Alert Rules
resource "azurerm_monitor_metric_alert" "high_cpu_frontend" {
  name                = "${local.naming_prefix}-frontend-high-cpu"
  resource_group_name = azurerm_resource_group.spoke.name
  scopes              = [azurerm_linux_virtual_machine_scale_set.frontend.id]
  description         = "High CPU usage on frontend VMSS"
  tags                = local.common_tags

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachineScaleSets"
    metric_name      = "Percentage CPU"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 85
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }
}

resource "azurerm_monitor_metric_alert" "high_cpu_backend" {
  name                = "${local.naming_prefix}-backend-high-cpu"
  resource_group_name = azurerm_resource_group.spoke.name
  scopes              = [azurerm_linux_virtual_machine_scale_set.backend.id]
  description         = "High CPU usage on backend VMSS"
  tags                = local.common_tags

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachineScaleSets"
    metric_name      = "Percentage CPU"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 85
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }
}