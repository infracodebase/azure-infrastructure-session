# Private DNS Zones for Private Link services
# Following Azure Private Link DNS integration best practices

# Private DNS Zones for common Azure services
locals {
  private_dns_zones = {
    "privatelink.blob.core.windows.net"          = "Storage Blob"
    "privatelink.table.core.windows.net"         = "Storage Table"
    "privatelink.queue.core.windows.net"         = "Storage Queue"
    "privatelink.file.core.windows.net"          = "Storage File"
    "privatelink.web.core.windows.net"           = "Storage Web"
    "privatelink.dfs.core.windows.net"           = "Storage DFS"
    "privatelink.documents.azure.com"            = "Cosmos DB"
    "privatelink.mongo.cosmos.azure.com"         = "Cosmos DB MongoDB"
    "privatelink.cassandra.cosmos.azure.com"     = "Cosmos DB Cassandra"
    "privatelink.gremlin.cosmos.azure.com"       = "Cosmos DB Gremlin"
    "privatelink.table.cosmos.azure.com"         = "Cosmos DB Table"
    "privatelink.postgres.database.azure.com"    = "PostgreSQL"
    "privatelink.mysql.database.azure.com"       = "MySQL"
    "privatelink.mariadb.database.azure.com"     = "MariaDB"
    "privatelink.vaultcore.azure.net"            = "Key Vault"
    "privatelink.managedhsm.azure.net"           = "Managed HSM"
    "privatelink.azurewebsites.net"              = "App Service"
    "privatelink.scm.azurewebsites.net"          = "App Service SCM"
    "privatelink.servicebus.windows.net"         = "Service Bus"
    "privatelink.azure-devices.net"              = "IoT Hub"
    "privatelink.azurecr.io"                     = "Container Registry"
    "privatelink.search.windows.net"             = "Search Service"
    "privatelink.azurehdinsight.net"             = "HDInsight"
    "privatelink.media.azure.net"                = "Media Services"
    "privatelink.cognitiveservices.azure.com"    = "Cognitive Services"
    "privatelink.afs.azure.net"                  = "Azure File Sync"
    "privatelink.datafactory.azure.net"          = "Data Factory"
    "privatelink.adf.azure.com"                  = "Data Factory Portal"
    "privatelink.redis.cache.windows.net"        = "Redis Cache"
    "privatelink.redisenterprise.cache.azure.net" = "Redis Enterprise"
    "privatelink.purview.azure.com"              = "Purview"
    "privatelink.digitaltwins.azure.net"         = "Digital Twins"
    "privatelink.azconfig.io"                    = "App Configuration"
    "privatelink.webpubsub.azure.com"            = "Web PubSub"
    "privatelink.azure-automation.net"           = "Automation"
    "privatelink.database.windows.net"           = "SQL Database"
    "privatelink.sql.azuresynapse.net"           = "Synapse SQL"
    "privatelink.dev.azuresynapse.net"           = "Synapse Dev"
    "privatelink.azuresynapse.net"               = "Synapse Studio"
    "privatelink.datalakestore.azure.net"        = "Data Lake Store"
    "privatelink.azuredatabricks.net"            = "Databricks"
    "privatelink.api.azureml.ms"                 = "Machine Learning"
    "privatelink.notebooks.azure.net"            = "Machine Learning Notebooks"
    "privatelink.service.signalr.net"            = "SignalR"
    "privatelink.monitor.azure.com"              = "Monitor"
    "privatelink.oms.opinsights.azure.com"       = "Log Analytics"
    "privatelink.ods.opinsights.azure.com"       = "Log Analytics"
    "privatelink.agentsvc.azure-automation.net"  = "Automation Agent"
    "privatelink.backup.windowsazure.com"        = "Backup"
  }
}

# Create Private DNS Zones
resource "azurerm_private_dns_zone" "main" {
  for_each = local.private_dns_zones

  name                = each.key
  resource_group_name = azurerm_resource_group.hub.name
  tags = merge(local.common_tags, {
    Service = each.value
  })
}

# Link Private DNS Zones to Hub VNet
resource "azurerm_private_dns_zone_virtual_network_link" "hub" {
  for_each = azurerm_private_dns_zone.main

  name                  = "${local.naming_prefix}-hub-link"
  resource_group_name   = azurerm_resource_group.hub.name
  private_dns_zone_name = each.value.name
  virtual_network_id    = azurerm_virtual_network.hub.id
  registration_enabled  = false
  tags                  = local.common_tags
}

# Link Private DNS Zones to Spoke VNet (will be created later)
resource "azurerm_private_dns_zone_virtual_network_link" "spoke" {
  for_each = azurerm_private_dns_zone.main

  name                  = "${local.naming_prefix}-spoke-link"
  resource_group_name   = azurerm_resource_group.hub.name
  private_dns_zone_name = each.value.name
  virtual_network_id    = azurerm_virtual_network.spoke.id
  registration_enabled  = false
  tags                  = local.common_tags
}