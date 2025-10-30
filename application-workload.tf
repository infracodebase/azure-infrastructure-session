# Application Workload Resources with Zone Redundancy
# Following Azure Well-Architected Framework for Reliability

# Public IP for Application Gateway (zone redundant)
resource "azurerm_public_ip" "app_gateway" {
  name                = "${local.naming_prefix}-appgw-pip"
  location            = azurerm_resource_group.spoke.location
  resource_group_name = azurerm_resource_group.spoke.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = local.availability_zones # Zone redundant
  tags                = local.common_tags
}

# Web Application Firewall Policy for Application Gateway
resource "azurerm_web_application_firewall_policy" "main" {
  name                = "${local.naming_prefix}-waf-policy"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  tags                = local.common_tags

  policy_settings {
    enabled                     = true
    mode                        = "Prevention"
    request_body_check          = true
    file_upload_limit_in_mb     = 100
    max_request_body_size_in_kb = 128
  }

  managed_rules {
    managed_rule_set {
      type    = "OWASP"
      version = "3.2"
    }

    managed_rule_set {
      type    = "Microsoft_BotManagerRuleSet"
      version = "0.1"
    }
  }
}

# Application Gateway with WAF v2 (zone redundant)
resource "azurerm_application_gateway" "main" {
  name                = "${local.naming_prefix}-appgw"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  zones               = local.availability_zones # Zone redundant
  tags                = local.common_tags

  sku {
    name     = var.app_gateway_sku
    tier     = var.app_gateway_sku
    capacity = 2 # Minimum for zone redundancy
  }

  # Autoscaling configuration
  autoscale_configuration {
    min_capacity = 2
    max_capacity = 10
  }

  firewall_policy_id = azurerm_web_application_firewall_policy.main.id

  gateway_ip_configuration {
    name      = "appgw-ip-configuration"
    subnet_id = azurerm_subnet.app_gateway.id
  }

  frontend_port {
    name = "frontend-port-80"
    port = 80
  }

  frontend_port {
    name = "frontend-port-443"
    port = 443
  }

  frontend_ip_configuration {
    name                 = "frontend-ip-configuration"
    public_ip_address_id = azurerm_public_ip.app_gateway.id
  }

  backend_address_pool {
    name = "frontend-backend-pool"
  }

  backend_http_settings {
    name                  = "frontend-backend-http-settings"
    cookie_based_affinity = "Disabled"
    path                  = "/"
    port                  = 80
    protocol              = "Http"
    request_timeout       = 60

    # Health probe
    probe_name = "frontend-health-probe"
  }

  http_listener {
    name                           = "frontend-listener"
    frontend_ip_configuration_name = "frontend-ip-configuration"
    frontend_port_name             = "frontend-port-80"
    protocol                       = "Http"
  }

  request_routing_rule {
    name                       = "frontend-routing-rule"
    rule_type                  = "Basic"
    http_listener_name         = "frontend-listener"
    backend_address_pool_name  = "frontend-backend-pool"
    backend_http_settings_name = "frontend-backend-http-settings"
    priority                   = 1
  }

  probe {
    name                = "frontend-health-probe"
    protocol            = "Http"
    path                = "/health"
    host                = "localhost"
    interval            = 30
    timeout             = 30
    unhealthy_threshold = 3

    match {
      status_code = ["200-399"]
    }
  }
}

# Internal Load Balancer (zone redundant)
resource "azurerm_lb" "internal" {
  name                = "${local.naming_prefix}-ilb"
  location            = azurerm_resource_group.spoke.location
  resource_group_name = azurerm_resource_group.spoke.name
  sku                 = "Standard" # Required for zone redundancy
  tags                = local.common_tags

  frontend_ip_configuration {
    name                          = "internal-frontend-ip"
    subnet_id                     = azurerm_subnet.internal_lb.id
    private_ip_address_allocation = "Dynamic"
    zones                         = local.availability_zones # Zone redundant
  }
}

# Internal Load Balancer Backend Pool
resource "azurerm_lb_backend_address_pool" "backend" {
  loadbalancer_id = azurerm_lb.internal.id
  name            = "backend-pool"
}

# Internal Load Balancer Rule
resource "azurerm_lb_rule" "backend" {
  loadbalancer_id                = azurerm_lb.internal.id
  name                           = "backend-rule"
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 80
  frontend_ip_configuration_name = "internal-frontend-ip"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.backend.id]
  probe_id                       = azurerm_lb_probe.backend.id
  enable_floating_ip             = false
  idle_timeout_in_minutes        = 4
}

# Internal Load Balancer Health Probe
resource "azurerm_lb_probe" "backend" {
  loadbalancer_id = azurerm_lb.internal.id
  name            = "backend-health-probe"
  protocol        = "Http"
  request_path    = "/health"
  port            = 80
  interval_in_seconds   = 15
  number_of_probes      = 2
}

# Generate SSH key for VM access
resource "tls_private_key" "vm_ssh" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# Frontend VM Scale Set (flexible, zone redundant)
resource "azurerm_linux_virtual_machine_scale_set" "frontend" {
  name                = "${local.naming_prefix}-frontend-vmss"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  sku                 = var.vm_frontend_sku
  instances           = var.vmss_frontend_capacity
  zones               = local.availability_zones # Zone redundant
  zone_balance        = true                     # Distribute across zones
  tags                = local.common_tags

  # Flexible orchestration mode for better availability
  orchestration_mode        = "Flexible"
  platform_fault_domain_count = 1 # Not applicable for flexible mode but required

  admin_username                  = var.admin_username
  disable_password_authentication = true

  admin_ssh_key {
    username   = var.admin_username
    public_key = tls_private_key.vm_ssh.public_key_openssh
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-focal"
    sku       = "20_04-lts-gen2"
    version   = "latest"
  }

  os_disk {
    storage_account_type = "Premium_LRS" # Better performance
    caching              = "ReadWrite"
  }

  network_interface {
    name    = "frontend-nic"
    primary = true

    ip_configuration {
      name                                         = "frontend-ip-config"
      primary                                      = true
      subnet_id                                    = azurerm_subnet.frontend.id
      application_gateway_backend_address_pool_ids = [azurerm_application_gateway.main.backend_address_pool[0].id]
    }
  }

  # Custom script to install and configure web server
  custom_data = base64encode(templatefile("${path.module}/scripts/frontend-init.sh", {
    environment = var.environment
  }))

  # Automatic OS upgrades
  automatic_os_upgrade_policy {
    disable_automatic_rollback  = false
    enable_automatic_os_upgrade = true
  }

  # Rolling upgrade policy
  rolling_upgrade_policy {
    max_batch_instance_percent              = 20
    max_unhealthy_instance_percent          = 20
    max_unhealthy_upgraded_instance_percent = 20
    pause_time_between_batches              = "PT0S"
  }

  upgrade_mode = "Automatic"

  # Health extension
  extension {
    name                       = "health-extension"
    publisher                  = "Microsoft.ManagedServices"
    type                       = "ApplicationHealthLinux"
    type_handler_version       = "1.0"
    auto_upgrade_minor_version = true

    settings = jsonencode({
      protocol    = "http"
      port        = 80
      requestPath = "/health"
    })
  }
}

# Backend VM Scale Set (flexible, zone redundant)
resource "azurerm_linux_virtual_machine_scale_set" "backend" {
  name                = "${local.naming_prefix}-backend-vmss"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  sku                 = var.vm_backend_sku
  instances           = var.vmss_backend_capacity
  zones               = local.availability_zones # Zone redundant
  zone_balance        = true                     # Distribute across zones
  tags                = local.common_tags

  # Flexible orchestration mode for better availability
  orchestration_mode        = "Flexible"
  platform_fault_domain_count = 1 # Not applicable for flexible mode but required

  admin_username                  = var.admin_username
  disable_password_authentication = true

  admin_ssh_key {
    username   = var.admin_username
    public_key = tls_private_key.vm_ssh.public_key_openssh
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-focal"
    sku       = "20_04-lts-gen2"
    version   = "latest"
  }

  os_disk {
    storage_account_type = "Premium_LRS" # Better performance
    caching              = "ReadWrite"
  }

  network_interface {
    name    = "backend-nic"
    primary = true

    ip_configuration {
      name                          = "backend-ip-config"
      primary                       = true
      subnet_id                     = azurerm_subnet.backend.id
      load_balancer_backend_address_pool_ids = [azurerm_lb_backend_address_pool.backend.id]
    }
  }

  # Custom script to install and configure application server
  custom_data = base64encode(templatefile("${path.module}/scripts/backend-init.sh", {
    environment = var.environment
  }))

  # Automatic OS upgrades
  automatic_os_upgrade_policy {
    disable_automatic_rollback  = false
    enable_automatic_os_upgrade = true
  }

  # Rolling upgrade policy
  rolling_upgrade_policy {
    max_batch_instance_percent              = 20
    max_unhealthy_instance_percent          = 20
    max_unhealthy_upgraded_instance_percent = 20
    pause_time_between_batches              = "PT0S"
  }

  upgrade_mode = "Automatic"

  # Health extension
  extension {
    name                       = "health-extension"
    publisher                  = "Microsoft.ManagedServices"
    type                       = "ApplicationHealthLinux"
    type_handler_version       = "1.0"
    auto_upgrade_minor_version = true

    settings = jsonencode({
      protocol    = "http"
      port        = 80
      requestPath = "/health"
    })
  }
}

# Autoscaling for Frontend VMSS
resource "azurerm_monitor_autoscale_setting" "frontend" {
  name                = "${local.naming_prefix}-frontend-autoscale"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  target_resource_id  = azurerm_linux_virtual_machine_scale_set.frontend.id
  tags                = local.common_tags

  profile {
    name = "default-profile"

    capacity {
      default = var.vmss_frontend_capacity
      minimum = 2  # Minimum for zone redundancy
      maximum = 20
    }

    # Scale out rule
    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.frontend.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "GreaterThan"
        threshold          = 75
      }

      scale_action {
        direction = "Increase"
        type      = "ChangeCount"
        value     = "2" # Scale by 2 instances
        cooldown  = "PT5M"
      }
    }

    # Scale in rule
    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.frontend.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "LessThan"
        threshold          = 30
      }

      scale_action {
        direction = "Decrease"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }
  }
}

# Autoscaling for Backend VMSS
resource "azurerm_monitor_autoscale_setting" "backend" {
  name                = "${local.naming_prefix}-backend-autoscale"
  resource_group_name = azurerm_resource_group.spoke.name
  location            = azurerm_resource_group.spoke.location
  target_resource_id  = azurerm_linux_virtual_machine_scale_set.backend.id
  tags                = local.common_tags

  profile {
    name = "default-profile"

    capacity {
      default = var.vmss_backend_capacity
      minimum = 2  # Minimum for zone redundancy
      maximum = 20
    }

    # Scale out rule
    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.backend.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "GreaterThan"
        threshold          = 75
      }

      scale_action {
        direction = "Increase"
        type      = "ChangeCount"
        value     = "2"
        cooldown  = "PT5M"
      }
    }

    # Scale in rule
    rule {
      metric_trigger {
        metric_name        = "Percentage CPU"
        metric_resource_id = azurerm_linux_virtual_machine_scale_set.backend.id
        time_grain         = "PT1M"
        statistic          = "Average"
        time_window        = "PT5M"
        time_aggregation   = "Average"
        operator           = "LessThan"
        threshold          = 30
      }

      scale_action {
        direction = "Decrease"
        type      = "ChangeCount"
        value     = "1"
        cooldown  = "PT5M"
      }
    }
  }
}