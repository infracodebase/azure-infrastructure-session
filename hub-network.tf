# Hub Landing Zone - Platform Landing Zone Subscription
# Connectivity and shared services infrastructure

# Resource Group for Hub (Platform Landing Zone)
resource "azurerm_resource_group" "hub" {
  name     = "${local.naming_prefix}-hub-rg"
  location = var.location
  tags     = local.common_tags
}

# DDoS Protection Plan (optional but recommended for production)
resource "azurerm_network_ddos_protection_plan" "main" {
  count               = var.enable_ddos_protection ? 1 : 0
  name                = "${local.naming_prefix}-ddos-plan"
  location            = azurerm_resource_group.hub.location
  resource_group_name = azurerm_resource_group.hub.name
  tags                = local.common_tags
}

# Hub Virtual Network
resource "azurerm_virtual_network" "hub" {
  name                = "${local.naming_prefix}-hub-vnet"
  location            = azurerm_resource_group.hub.location
  resource_group_name = azurerm_resource_group.hub.name
  address_space       = var.hub_vnet_address_space
  dns_servers         = ["168.63.129.16"] # Azure-provided DNS

  # Enable DDoS protection if configured
  dynamic "ddos_protection_plan" {
    for_each = var.enable_ddos_protection ? [1] : []
    content {
      id     = azurerm_network_ddos_protection_plan.main[0].id
      enable = true
    }
  }

  tags = local.common_tags
}

# Gateway Subnet for VPN/ExpressRoute
resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet" # Must be exactly "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.hub.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.gateway_subnet_prefix]
}

# Azure Bastion Subnet
resource "azurerm_subnet" "bastion" {
  name                 = "AzureBastionSubnet" # Must be exactly "AzureBastionSubnet"
  resource_group_name  = azurerm_resource_group.hub.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.azure_bastion_subnet_prefix]
}

# Azure Firewall Subnet
resource "azurerm_subnet" "firewall" {
  name                 = "AzureFirewallSubnet" # Must be exactly "AzureFirewallSubnet"
  resource_group_name  = azurerm_resource_group.hub.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = [var.firewall_subnet_prefix]
}

# Shared Services Subnet
resource "azurerm_subnet" "shared_services" {
  name                 = "${local.naming_prefix}-shared-subnet"
  resource_group_name  = azurerm_resource_group.hub.name
  virtual_network_name = azurerm_virtual_network.hub.name
  address_prefixes     = ["10.0.1.0/24"]

  # Enable private endpoint support
  private_endpoint_network_policies_enabled = false
  service_endpoints = [
    "Microsoft.Storage",
    "Microsoft.KeyVault",
    "Microsoft.Sql",
    "Microsoft.Web"
  ]
}

# Network Security Group for Shared Services
resource "azurerm_network_security_group" "shared_services" {
  name                = "${local.naming_prefix}-shared-nsg"
  location            = azurerm_resource_group.hub.location
  resource_group_name = azurerm_resource_group.hub.name
  tags                = local.common_tags

  # Allow inbound from spoke networks
  security_rule {
    name                       = "AllowSpokeInbound"
    priority                   = 1000
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefixes    = var.spoke_vnet_address_space
    destination_address_prefix = "*"
  }

  # Deny all other inbound traffic
  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# Associate NSG with Shared Services subnet
resource "azurerm_subnet_network_security_group_association" "shared_services" {
  subnet_id                 = azurerm_subnet.shared_services.id
  network_security_group_id = azurerm_network_security_group.shared_services.id
}

# Public IP for Azure Bastion
resource "azurerm_public_ip" "bastion" {
  name                = "${local.naming_prefix}-bastion-pip"
  location            = azurerm_resource_group.hub.location
  resource_group_name = azurerm_resource_group.hub.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = local.availability_zones
  tags                = local.common_tags
}

# Azure Bastion Host
resource "azurerm_bastion_host" "main" {
  name                = "${local.naming_prefix}-bastion"
  location            = azurerm_resource_group.hub.location
  resource_group_name = azurerm_resource_group.hub.name
  sku                 = "Standard"
  tags                = local.common_tags

  # Enable additional features for Standard SKU
  copy_paste_enabled     = true
  file_copy_enabled      = true
  ip_connect_enabled     = true
  shareable_link_enabled = true
  tunneling_enabled      = true

  ip_configuration {
    name                 = "bastion-ip-config"
    subnet_id            = azurerm_subnet.bastion.id
    public_ip_address_id = azurerm_public_ip.bastion.id
  }
}

# Public IP for Azure Firewall
resource "azurerm_public_ip" "firewall" {
  name                = "${local.naming_prefix}-firewall-pip"
  location            = azurerm_resource_group.hub.location
  resource_group_name = azurerm_resource_group.hub.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = local.availability_zones
  tags                = local.common_tags
}

# Azure Firewall
resource "azurerm_firewall" "main" {
  name                = "${local.naming_prefix}-firewall"
  location            = azurerm_resource_group.hub.location
  resource_group_name = azurerm_resource_group.hub.name
  sku_name            = "AZFW_VNet"
  sku_tier            = "Standard"
  zones               = local.availability_zones
  tags                = local.common_tags

  ip_configuration {
    name                 = "firewall-ip-config"
    subnet_id            = azurerm_subnet.firewall.id
    public_ip_address_id = azurerm_public_ip.firewall.id
  }
}

# Firewall Network Rules - Allow basic connectivity
resource "azurerm_firewall_network_rule_collection" "main" {
  name                = "${local.naming_prefix}-network-rules"
  azure_firewall_name = azurerm_firewall.main.name
  resource_group_name = azurerm_resource_group.hub.name
  priority            = 100
  action              = "Allow"

  rule {
    name = "AllowDNS"
    source_addresses = [
      "*",
    ]
    destination_ports = [
      "53",
    ]
    destination_addresses = [
      "8.8.8.8",
      "8.8.4.4",
    ]
    protocols = [
      "TCP",
      "UDP",
    ]
  }

  rule {
    name = "AllowHTTP"
    source_addresses = [
      "*",
    ]
    destination_ports = [
      "80",
      "443",
    ]
    destination_addresses = [
      "*",
    ]
    protocols = [
      "TCP",
    ]
  }
}

# Route Table for spoke networks (force traffic through firewall)
resource "azurerm_route_table" "spoke_routes" {
  name                          = "${local.naming_prefix}-spoke-rt"
  location                      = azurerm_resource_group.hub.location
  resource_group_name           = azurerm_resource_group.hub.name
  disable_bgp_route_propagation = false
  tags                          = local.common_tags
}

# Default route to firewall
resource "azurerm_route" "default_to_firewall" {
  name                = "default-to-firewall"
  resource_group_name = azurerm_resource_group.hub.name
  route_table_name    = azurerm_route_table.spoke_routes.name
  address_prefix      = "0.0.0.0/0"
  next_hop_type       = "VirtualAppliance"
  next_hop_in_ip_address = azurerm_firewall.main.ip_configuration[0].private_ip_address
}