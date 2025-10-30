# Azure Landing Zone - Main Infrastructure
# Following Azure Well-Architected Framework principles

terraform {
  required_version = ">= 1.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

# Configure the Microsoft Azure Provider
provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
    }
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

# Generate random suffix for globally unique names
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# Data sources for existing infrastructure
data "azurerm_client_config" "current" {}

# Local values for common tags and naming
locals {
  # Common tags following Azure Well-Architected Framework
  common_tags = {
    Environment   = var.environment
    Project       = var.project_name
    Owner         = var.owner
    CostCenter    = var.cost_center
    CreatedBy     = "Terraform"
    Architecture  = "Azure-Landing-Zone"
    Compliance    = "WAF-Compliant"
  }

  # Naming convention
  naming_prefix = "${var.project_name}-${var.environment}"

  # Availability zones for the region
  availability_zones = ["1", "2", "3"]
}