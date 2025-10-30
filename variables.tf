# Variables for Azure Landing Zone Infrastructure

# Core Configuration
variable "project_name" {
  description = "Name of the project for resource naming"
  type        = string
  default     = "azlz"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "Project name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "East US 2"
}

variable "owner" {
  description = "Owner of the infrastructure"
  type        = string
  default     = "Platform Team"
}

variable "cost_center" {
  description = "Cost center for billing"
  type        = string
  default     = "IT-Infrastructure"
}

# Network Configuration
variable "hub_vnet_address_space" {
  description = "Address space for the hub virtual network"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "spoke_vnet_address_space" {
  description = "Address space for the spoke virtual network"
  type        = list(string)
  default     = ["10.1.0.0/16"]
}

variable "gateway_subnet_prefix" {
  description = "Address prefix for the gateway subnet in hub"
  type        = string
  default     = "10.0.255.0/27"
}

variable "azure_bastion_subnet_prefix" {
  description = "Address prefix for Azure Bastion subnet"
  type        = string
  default     = "10.0.254.0/27"
}

variable "firewall_subnet_prefix" {
  description = "Address prefix for Azure Firewall subnet"
  type        = string
  default     = "10.0.253.0/26"
}

# Application Configuration
variable "app_gateway_sku" {
  description = "SKU for Application Gateway"
  type        = string
  default     = "WAF_v2"

  validation {
    condition     = contains(["Standard_v2", "WAF_v2"], var.app_gateway_sku)
    error_message = "Application Gateway SKU must be Standard_v2 or WAF_v2."
  }
}

variable "vm_frontend_sku" {
  description = "VM SKU for frontend virtual machines"
  type        = string
  default     = "Standard_B2s"
}

variable "vm_backend_sku" {
  description = "VM SKU for backend virtual machines"
  type        = string
  default     = "Standard_B2ms"
}

variable "vmss_frontend_capacity" {
  description = "Initial capacity for frontend VM Scale Set"
  type        = number
  default     = 3

  validation {
    condition     = var.vmss_frontend_capacity >= 1 && var.vmss_frontend_capacity <= 100
    error_message = "Frontend VMSS capacity must be between 1 and 100."
  }
}

variable "vmss_backend_capacity" {
  description = "Initial capacity for backend VM Scale Set"
  type        = number
  default     = 3

  validation {
    condition     = var.vmss_backend_capacity >= 1 && var.vmss_backend_capacity <= 100
    error_message = "Backend VMSS capacity must be between 1 and 100."
  }
}

# Security Configuration
variable "admin_username" {
  description = "Admin username for virtual machines"
  type        = string
  default     = "azureadmin"
}

variable "key_vault_sku" {
  description = "SKU for Azure Key Vault"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "premium"], var.key_vault_sku)
    error_message = "Key Vault SKU must be standard or premium."
  }
}

# Monitoring Configuration
variable "log_retention_days" {
  description = "Log retention period in days"
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Log retention must be between 30 and 730 days."
  }
}

# Enable/Disable Features
variable "enable_ddos_protection" {
  description = "Enable DDoS protection plan"
  type        = bool
  default     = true
}

variable "enable_private_endpoints" {
  description = "Enable private endpoints for PaaS services"
  type        = bool
  default     = true
}

variable "enable_defender_for_cloud" {
  description = "Enable Microsoft Defender for Cloud"
  type        = bool
  default     = true
}