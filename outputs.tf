# Outputs for Azure Landing Zone Infrastructure

# Resource Group Information
output "hub_resource_group_name" {
  description = "Name of the hub resource group"
  value       = azurerm_resource_group.hub.name
}

output "spoke_resource_group_name" {
  description = "Name of the spoke resource group"
  value       = azurerm_resource_group.spoke.name
}

# Network Information
output "hub_vnet_id" {
  description = "ID of the hub virtual network"
  value       = azurerm_virtual_network.hub.id
}

output "spoke_vnet_id" {
  description = "ID of the spoke virtual network"
  value       = azurerm_virtual_network.spoke.id
}

output "application_gateway_public_ip" {
  description = "Public IP address of the Application Gateway"
  value       = azurerm_public_ip.app_gateway.ip_address
}

output "azure_bastion_fqdn" {
  description = "FQDN of the Azure Bastion host"
  value       = azurerm_bastion_host.main.dns_name
}

# Security Information
output "key_vault_uri" {
  description = "URI of the Azure Key Vault"
  value       = azurerm_key_vault.main.vault_uri
  sensitive   = true
}

output "key_vault_name" {
  description = "Name of the Azure Key Vault"
  value       = azurerm_key_vault.main.name
}

# Monitoring Information
output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.id
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = azurerm_log_analytics_workspace.main.name
}

# VM Scale Set Information
output "frontend_vmss_id" {
  description = "ID of the frontend VM Scale Set"
  value       = azurerm_linux_virtual_machine_scale_set.frontend.id
}

output "backend_vmss_id" {
  description = "ID of the backend VM Scale Set"
  value       = azurerm_linux_virtual_machine_scale_set.backend.id
}

# Load Balancer Information
output "internal_load_balancer_private_ip" {
  description = "Private IP address of the internal load balancer"
  value       = azurerm_lb.internal.frontend_ip_configuration[0].private_ip_address
}

# Firewall Information
output "azure_firewall_private_ip" {
  description = "Private IP address of Azure Firewall"
  value       = azurerm_firewall.main.ip_configuration[0].private_ip_address
}

# DNS Information
output "private_dns_zones" {
  description = "List of private DNS zones created"
  value = {
    for k, v in azurerm_private_dns_zone.main : k => v.name
  }
}

# Deployment Information
output "deployment_info" {
  description = "Deployment information and next steps"
  value = {
    environment           = var.environment
    location             = var.location
    resource_group_hub   = azurerm_resource_group.hub.name
    resource_group_spoke = azurerm_resource_group.spoke.name
    zones_deployed       = local.availability_zones
    next_steps = [
      "Configure DNS settings in your domain registrar to point to Application Gateway IP: ${azurerm_public_ip.app_gateway.ip_address}",
      "Access Azure Bastion at: ${azurerm_bastion_host.main.dns_name}",
      "Review monitoring dashboards in Log Analytics workspace: ${azurerm_log_analytics_workspace.main.name}",
      "Configure application deployment pipelines to target the VM Scale Sets"
    ]
  }
}