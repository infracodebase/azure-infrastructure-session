# Azure Landing Zone - Cost Breakdown Analysis

This document provides a comprehensive cost breakdown for the Azure Landing Zone infrastructure, following the **Cost Optimization** pillar of the Azure Well-Architected Framework.

## 📊 Executive Summary

| Environment | Monthly Cost (USD) | Annual Cost (USD) | Key Drivers |
|-------------|-------------------|-------------------|-------------|
| **Development** | $485 - $725 | $5,820 - $8,700 | Small VM sizes, minimal scaling |
| **Staging** | $875 - $1,350 | $10,500 - $16,200 | Medium VM sizes, moderate scaling |
| **Production** | $2,180 - $3,850 | $26,160 - $46,200 | Large VM sizes, high availability, scaling |

*Estimates based on East US 2 region, 24x7 operation, typical usage patterns*

---

## 💰 Detailed Cost Breakdown by Service

### 🖥️ **Compute Services**

#### Virtual Machine Scale Sets
| Resource | Dev | Staging | Production | Notes |
|----------|-----|---------|------------|-------|
| **Frontend VMSS** | | | | |
| - VM Size | Standard_B2s | Standard_D2s_v3 | Standard_D4s_v3 | Web servers |
| - Instance Count | 2-4 instances | 3-6 instances | 3-12 instances | Auto-scaling |
| - Monthly Cost | $75-150 | $180-360 | $540-2,160 | Premium SSD included |
| **Backend VMSS** | | | | |
| - VM Size | Standard_B2ms | Standard_D2s_v3 | Standard_D8s_v3 | App servers |
| - Instance Count | 2-4 instances | 3-6 instances | 3-12 instances | Auto-scaling |
| - Monthly Cost | $90-180 | $180-360 | $1,080-4,320 | Premium SSD included |

**Compute Subtotal:**
- **Development:** $165-330/month
- **Staging:** $360-720/month
- **Production:** $1,620-6,480/month

#### Cost Optimization Tips:
- ✅ Use Azure Hybrid Benefit (save up to 40%)
- ✅ Consider Reserved Instances (save up to 72%)
- ✅ Implement proper auto-scaling policies
- ✅ Use Spot VMs for non-critical workloads (save up to 90%)

---

### 🌐 **Networking Services**

#### Application Gateway
| Component | Dev | Staging | Production | Notes |
|-----------|-----|---------|------------|-------|
| **Application Gateway** | | | | |
| - SKU | WAF_v2 | WAF_v2 | WAF_v2 | Web Application Firewall |
| - Capacity Units | 2-4 CU | 2-6 CU | 2-10 CU | Auto-scaling |
| - Data Processing | 50 GB | 200 GB | 1,000 GB | Inbound/outbound traffic |
| - Monthly Cost | $95-120 | $135-185 | $275-485 | WAF rules included |

#### Load Balancers
| Component | Dev | Staging | Production | Notes |
|-----------|-----|---------|------------|-------|
| **Internal Load Balancer** | | | | |
| - SKU | Standard | Standard | Standard | Zone redundant |
| - Rules | 5 rules | 10 rules | 15 rules | Backend health probes |
| - Data Processing | 10 GB | 50 GB | 200 GB | Internal traffic |
| - Monthly Cost | $25 | $35 | $65 | Health probe costs |

#### Azure Firewall
| Component | Dev | Staging | Production | Notes |
|-----------|-----|---------|------------|-------|
| **Azure Firewall** | | | | |
| - SKU | Standard | Standard | Premium | Threat intelligence |
| - Data Processing | 50 GB | 200 GB | 1,000 GB | Network filtering |
| - Monthly Cost | $695 | $745 | $1,295 | Always-on service |

#### Other Networking
| Component | All Environments | Notes |
|-----------|------------------|-------|
| **DDoS Protection Plan** | $2,944/month | Shared across subscriptions |
| **Public IP Addresses** | $4-12/month | Standard SKU, zone redundant |
| **Azure Bastion** | $87/month | Standard SKU |
| **VNet Peering** | $10-50/month | Based on data transfer |

**Networking Subtotal:**
- **Development:** $921-1,221/month (with DDoS)
- **Staging:** $1,021-1,421/month (with DDoS)
- **Production:** $4,365-4,865/month (with DDoS)

*Note: DDoS Protection can be shared across multiple subscriptions to reduce per-environment cost*

---

### 🔐 **Security Services**

#### Azure Key Vault
| Component | Dev | Staging | Production | Notes |
|-----------|-----|---------|------------|-------|
| **Key Vault** | | | | |
| - SKU | Standard | Standard | Premium | HSM backing for Premium |
| - Operations | 1,000/month | 5,000/month | 50,000/month | Certificate/secret operations |
| - Certificates | 5 certs | 10 certs | 25 certs | SSL certificates |
| - Monthly Cost | $3 | $8 | $180 | Premium HSM significantly higher |

#### Microsoft Defender for Cloud
| Component | Per Subscription | Notes |
|-----------|------------------|-------|
| **VMs Protection** | $15/VM/month | All VM instances |
| **App Services** | $15/instance/month | If using App Services |
| **Storage** | $10/storage account/month | Advanced threat protection |
| **Key Vault** | $2/vault/month | Access analytics |

**Defender Monthly Cost:**
- **Development:** $60-90/month (4-6 VMs)
- **Staging:** $90-180/month (6-12 VMs)
- **Production:** $180-360/month (12-24 VMs)

**Security Subtotal:**
- **Development:** $63-93/month
- **Staging:** $98-188/month
- **Production:** $362-542/month

---

### 📊 **Monitoring & Management**

#### Log Analytics & Application Insights
| Component | Dev | Staging | Production | Notes |
|-----------|-----|---------|------------|-------|
| **Log Analytics** | | | | |
| - Data Ingestion | 5 GB/day | 20 GB/day | 100 GB/day | Logs from all resources |
| - Data Retention | 30 days | 90 days | 365 days | Compliance requirements |
| - Monthly Cost | $11 | $45 | $270 | Pay-as-you-go pricing |
| **Application Insights** | | | | |
| - Data Ingestion | 2 GB/day | 8 GB/day | 40 GB/day | Application telemetry |
| - Monthly Cost | $5 | $18 | $108 | Web tests included |

#### Storage for Diagnostics
| Component | Dev | Staging | Production | Notes |
|-----------|-----|---------|------------|-------|
| **Storage Account** | | | | |
| - Storage Type | ZRS | ZRS | ZRS | Zone-redundant storage |
| - Capacity | 100 GB | 500 GB | 2,000 GB | Diagnostic logs, backups |
| - Transactions | 100K | 500K | 2M | Read/write operations |
| - Monthly Cost | $8 | $35 | $125 | Hot tier pricing |

**Monitoring Subtotal:**
- **Development:** $24/month
- **Staging:** $98/month
- **Production:** $503/month

---

### 🌍 **Data Transfer Costs**

| Type | Dev | Staging | Production | Notes |
|------|-----|---------|------------|-------|
| **Inbound Data** | Free | Free | Free | No charge for inbound |
| **Outbound Data** | | | | |
| - First 100 GB | Free | Free | Free | Monthly allowance |
| - 100 GB - 10 TB | $0.087/GB | $0.087/GB | $0.087/GB | Standard rates |
| - 10 TB - 50 TB | $0.083/GB | $0.083/GB | $0.083/GB | Volume discount |
| **Estimated Monthly** | | | | |
| - Data Transfer Out | 50 GB | 200 GB | 1,000 GB | Web traffic, APIs |
| - Monthly Cost | $0 | $9 | $78 | First 100 GB free |

---

## 📈 **Total Monthly Cost Summary**

### Development Environment
| Service Category | Monthly Cost (USD) |
|------------------|-------------------|
| Compute (VMSS) | $165 - $330 |
| Networking | $221 - $421* |
| Security | $63 - $93 |
| Monitoring | $24 |
| Data Transfer | $0 |
| **TOTAL** | **$473 - $868** |

*Without shared DDoS Protection Plan

### Staging Environment
| Service Category | Monthly Cost (USD) |
|------------------|-------------------|
| Compute (VMSS) | $360 - $720 |
| Networking | $321 - $621* |
| Security | $98 - $188 |
| Monitoring | $98 |
| Data Transfer | $9 |
| **TOTAL** | **$886 - $1,636** |

*Without shared DDoS Protection Plan

### Production Environment
| Service Category | Monthly Cost (USD) |
|------------------|-------------------|
| Compute (VMSS) | $1,620 - $6,480 |
| Networking | $665 - $1,165* |
| Security | $362 - $542 |
| Monitoring | $503 |
| Data Transfer | $78 |
| **TOTAL** | **$3,228 - $8,768** |

*Without shared DDoS Protection Plan

---

## 🎯 **Cost Optimization Strategies**

### 1. **Compute Optimization**
- **Azure Hybrid Benefit:** Save up to 40% on Windows VMs
- **Reserved Instances:** 1-year (save ~30%) or 3-year (save ~50%) commitments
- **Spot VMs:** Use for development and testing (save up to 90%)
- **Right-sizing:** Regular review of VM performance metrics
- **Auto-scaling:** Implement aggressive scaling policies for dev/test

### 2. **Networking Optimization**
- **DDoS Protection:** Share plan across multiple subscriptions
- **Application Gateway:** Use basic tier for development
- **Azure Firewall:** Consider Firewall Basic for non-production
- **Bandwidth:** Monitor and optimize data transfer patterns

### 3. **Storage Optimization**
- **Lifecycle Management:** Automatic tiering (Hot → Cool → Archive)
- **Redundancy:** Use LRS for development, ZRS/GRS for production
- **Cleanup:** Automated deletion of old logs and diagnostics

### 4. **Monitoring Optimization**
- **Log Analytics:** Tune retention policies by log type
- **Data Collection:** Filter unnecessary logs at source
- **Alerting:** Optimize alert rules to reduce noise and costs

---

## 📊 **Cost Management Tools & Practices**

### Azure Cost Management Features
- **Budgets & Alerts:** Set spending limits with email notifications
- **Cost Analysis:** Track spending by resource, resource group, or tag
- **Recommendations:** AI-powered cost optimization suggestions
- **Reserved Instance Advisor:** Identify RI opportunities

### Tagging Strategy for Cost Allocation
```hcl
# Example from main.tf
local.common_tags = {
  Environment   = var.environment
  Project       = var.project_name
  CostCenter    = var.cost_center
  Owner         = var.owner
  CreatedBy     = "Terraform"
  Architecture  = "Azure-Landing-Zone"
}
```

### Monthly Cost Review Checklist
- [ ] Review VM utilization and right-size instances
- [ ] Check auto-scaling effectiveness and adjust policies
- [ ] Analyze data transfer patterns and optimize
- [ ] Review storage usage and implement lifecycle policies
- [ ] Validate Reserved Instance recommendations
- [ ] Check for unused or orphaned resources

---

## 💡 **Quick Cost Wins**

### Immediate Actions (Save 20-40%)
1. **Enable auto-shutdown** for development VMs
2. **Implement aggressive auto-scaling** for non-production
3. **Use B-series VMs** for development workloads
4. **Clean up unused** public IPs, storage accounts, and snapshots

### Medium-term Actions (Save 30-60%)
1. **Purchase Reserved Instances** for predictable workloads
2. **Implement Azure Hybrid Benefit** for Windows workloads
3. **Optimize Application Gateway** capacity and features
4. **Consolidate logging** and monitoring across environments

### Long-term Actions (Save 40-70%)
1. **Architect for spot instances** in non-critical workloads
2. **Implement multi-region** cost optimization strategies
3. **Consider Azure VMware Solution** for large Windows estates
4. **Evaluate serverless alternatives** for appropriate workloads

---

## 🔍 **Cost Monitoring Queries**

### Useful KQL Queries for Cost Analysis

```kql
// Monthly cost trend by resource type
AzureActivity
| where TimeGenerated >= ago(90d)
| where ActivityStatus == "Succeeded"
| summarize Operations = count() by bin(TimeGenerated, 1d), ResourceProvider
| render timechart

// Top 10 most expensive resources
Usage
| where TimeGenerated >= ago(30d)
| summarize TotalCost = sum(PretaxCost) by ResourceId
| top 10 by TotalCost desc

// Cost by environment tag
Usage
| where TimeGenerated >= ago(30d)
| extend Environment = tostring(Tags.Environment)
| summarize TotalCost = sum(PretaxCost) by Environment
| render piechart
```

---

## 📋 **Cost Estimation Template**

Use this template to estimate costs for your specific requirements:

```
Environment: ___________
Region: ___________
Expected Load: ___________

Compute:
- Frontend VMs: _____ instances × $_____ = $_____
- Backend VMs: _____ instances × $_____ = $_____

Networking:
- Application Gateway: $_____
- Load Balancers: $_____
- Firewall: $_____
- DDoS Protection: $_____ (÷ subscriptions)

Security:
- Key Vault: $_____
- Defender for Cloud: $_____

Monitoring:
- Log Analytics: _____ GB/day × $_____ = $_____
- Storage: _____ GB × $_____ = $_____

Data Transfer:
- Outbound: _____ GB × $_____ = $_____

TOTAL MONTHLY: $_____
TOTAL ANNUAL: $_____
```

---

**Last Updated:** $(date)
**Next Review:** Quarterly cost optimization review recommended

---

*This cost breakdown is based on Azure pricing as of 2024 and may vary based on actual usage, region selection, and current Azure pricing. Always use the Azure Pricing Calculator for the most up-to-date estimates.*