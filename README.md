# Azure Landing Zone with Terraform

This Terraform configuration implements a comprehensive Azure Landing Zone following the [Microsoft Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/pillars) and Azure Landing Zone best practices.

## Architecture Overview

The implementation follows a **hub-spoke network topology** with the following components:

### Hub Landing Zone (Platform Landing Zone Subscription)
- **Azure Virtual Network Hub** - Central connectivity point
- **Azure Firewall** - Network security and traffic inspection
- **Azure Bastion** - Secure RDP/SSH access to VMs
- **VPN/ExpressRoute Gateway** - Hybrid connectivity (subnet prepared)
- **Private DNS Zones** - DNS resolution for Private Link services
- **DDoS Protection Plan** - Network-level protection

### Spoke Landing Zone (Application Landing Zone Subscription)
- **Azure Virtual Network Spoke** - Application workload network
- **Application Gateway + WAF** - Layer 7 load balancer with web application firewall
- **VM Scale Sets** - Zone-redundant compute resources
  - Frontend VMSS (web servers) across 3 availability zones
  - Backend VMSS (application servers) across 3 availability zones
- **Internal Load Balancer** - Layer 4 load balancing for backend tier
- **Network Security Groups** - Micro-segmentation and security rules

### Security & Monitoring
- **Azure Key Vault** - Secrets and certificate management
- **Log Analytics Workspace** - Centralized logging and monitoring
- **Application Insights** - Application performance monitoring
- **Azure Storage Account** - Diagnostic logs and data storage
- **Microsoft Defender for Cloud** - Security posture management
- **Private Endpoints** - Secure access to PaaS services

## Well-Architected Framework Pillars

### 🛡️ Security
- Network micro-segmentation with NSGs
- Azure Firewall for network-level security
- Web Application Firewall (WAF) for application protection
- Private endpoints for PaaS services
- Key Vault for secrets management
- Microsoft Defender for Cloud integration
- Azure Bastion for secure VM access

### 🚀 Reliability
- Zone-redundant deployments across 3 availability zones
- Auto-scaling for VM Scale Sets
- Health probes and monitoring
- Redundant load balancers (L4 and L7)
- Data replication with ZRS storage

### ⚡ Performance Efficiency
- Premium storage for VMs
- Application Gateway with autoscaling
- Internal load balancer for backend traffic
- Optimized VM sizes based on workload

### 💰 Cost Optimization
- Auto-scaling to match demand
- Appropriate VM SKUs for each tier
- Storage optimization with lifecycle policies
- Resource tagging for cost allocation

### 🔧 Operational Excellence
- Infrastructure as Code with Terraform
- Comprehensive monitoring and alerting
- Diagnostic logging for all resources
- Automated deployments and scaling

## Prerequisites

- [Terraform](https://terraform.io/downloads.html) >= 1.0
- [Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli) >= 2.40
- Azure subscription with appropriate permissions

## Quick Start

1. **Clone and configure**:
   ```bash
   git clone <repository-url>
   cd azure-landing-zone
   cp terraform.tfvars.example terraform.tfvars
   ```

2. **Edit terraform.tfvars** with your specific values:
   ```hcl
   project_name = "your-project"
   environment  = "dev"
   location     = "East US 2"
   ```

3. **Login to Azure**:
   ```bash
   az login
   az account set --subscription "your-subscription-id"
   ```

4. **Deploy the infrastructure**:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Configuration

### Key Variables

| Variable | Description | Default | Required |
|----------|-------------|---------|----------|
| `project_name` | Project name for resource naming | `azlz` | No |
| `environment` | Environment (dev, staging, prod) | `dev` | No |
| `location` | Azure region | `East US 2` | No |
| `hub_vnet_address_space` | Hub VNet CIDR blocks | `["10.0.0.0/16"]` | No |
| `spoke_vnet_address_space` | Spoke VNet CIDR blocks | `["10.1.0.0/16"]` | No |
| `vmss_frontend_capacity` | Frontend VMSS initial capacity | `3` | No |
| `vmss_backend_capacity` | Backend VMSS initial capacity | `3` | No |
| `enable_ddos_protection` | Enable DDoS protection | `true` | No |
| `enable_private_endpoints` | Enable private endpoints | `true` | No |

### Network Design

```
Hub VNet (10.0.0.0/16)
├── GatewaySubnet (10.0.255.0/27)
├── AzureBastionSubnet (10.0.254.0/27)
├── AzureFirewallSubnet (10.0.253.0/26)
└── Shared Services (10.0.1.0/24)

Spoke VNet (10.1.0.0/16)
├── Application Gateway (10.1.0.0/24)
├── Frontend Tier (10.1.1.0/24)
├── Backend Tier (10.1.2.0/24)
├── Internal LB (10.1.3.0/28)
└── Private Endpoints (10.1.4.0/24)
```

## Deployment Outputs

After successful deployment, you'll receive:

- Application Gateway public IP address
- Azure Bastion FQDN for secure access
- Key Vault URI for secrets management
- Log Analytics workspace details
- Next steps for configuration

## Scaling and Management

### Auto-scaling
- Frontend VMSS: scales 2-20 instances based on CPU usage
- Backend VMSS: scales 2-20 instances based on CPU usage
- Application Gateway: scales 2-10 capacity units based on traffic

### Monitoring
- All resources send diagnostics to Log Analytics
- Performance metrics and health probes
- Custom alerts for high CPU usage
- Security events and audit logs

### Security Access
- VMs accessible only through Azure Bastion
- Application accessible through Application Gateway
- All PaaS services use private endpoints
- Network traffic inspected by Azure Firewall

## Maintenance

### Updates
- VMs configured for automatic security updates
- Infrastructure updates via Terraform
- Application deployments through CI/CD pipelines

### Backup
- VM scale sets use managed disks with snapshot policies
- Key Vault with soft delete and purge protection
- Storage accounts with versioning and retention

## Troubleshooting

### Common Issues

1. **Deployment fails due to naming conflicts**:
   - Random suffix is added to globally unique resources
   - Check Azure portal for existing resources

2. **Network connectivity issues**:
   - Verify NSG rules and routing tables
   - Check Azure Firewall rules
   - Confirm VNet peering status

3. **VM Scale Set health issues**:
   - Review application health probes
   - Check VM startup scripts in `/var/log/cloud-init.log`
   - Verify load balancer backend pool health

### Debugging Commands

```bash
# Check Terraform state
terraform show
terraform state list

# Azure CLI debugging
az network vnet list --query "[].{Name:name, ResourceGroup:resourceGroup}"
az vmss list --query "[].{Name:name, ResourceGroup:resourceGroup, Capacity:sku.capacity}"
```

## Cost Estimation

Comprehensive cost breakdown for different environments:

| Environment | Monthly Cost (USD) | Annual Cost (USD) | Key Characteristics |
|-------------|-------------------|-------------------|---------------------|
| **Development** | $585 - $925 | $7,020 - $11,100 | Small VMs, shared services, basic monitoring |
| **Staging** | $1,075 - $1,685 | $12,900 - $20,220 | Medium VMs, moderate scaling, enhanced monitoring |
| **Production** | $3,230 - $8,770 | $38,760 - $105,240 | Large VMs, high availability, premium features |

*Estimates include all infrastructure components. Costs vary based on actual usage, region, and optimization strategies.*

### 📊 Detailed Cost Analysis

- **[COST_BREAKDOWN.md](./COST_BREAKDOWN.md)** - Complete cost analysis with optimization strategies
- **[COST_COMPARISON.csv](./COST_COMPARISON.csv)** - Detailed service-by-service cost comparison
- **[scripts/cost-calculator.sh](./scripts/cost-calculator.sh)** - Interactive cost estimation tool

### 💡 Cost Optimization

Key savings opportunities:
- **Reserved Instances**: Save 30-72% on predictable workloads
- **Azure Hybrid Benefit**: Save up to 40% on Windows VMs
- **Auto-scaling**: Optimize resource usage based on demand
- **Spot VMs**: Save up to 90% on development/testing workloads

Run the interactive cost calculator:
```bash
./scripts/cost-calculator.sh
```

## Support

For issues and questions:
1. Check the troubleshooting section
2. Review Azure documentation
3. Open an issue in this repository
4. Contact your Azure support team

## License

This project is licensed under the MIT License - see the LICENSE file for details.

---

Built with ❤️ following Azure Well-Architected Framework principles