#!/bin/bash
# Azure Landing Zone Cost Calculator
# Interactive script to estimate monthly costs based on configuration

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default pricing (East US 2, as of 2024)
declare -A VM_PRICING=(
    ["Standard_B2s"]="36.79"      # 2 vCPU, 4GB RAM
    ["Standard_B2ms"]="73.58"     # 2 vCPU, 8GB RAM
    ["Standard_D2s_v3"]="87.60"   # 2 vCPU, 8GB RAM
    ["Standard_D4s_v3"]="175.20"  # 4 vCPU, 16GB RAM
    ["Standard_D8s_v3"]="350.40"  # 8 vCPU, 32GB RAM
    ["Standard_D16s_v3"]="700.80" # 16 vCPU, 64GB RAM
)

declare -A FIXED_COSTS=(
    ["app_gateway_base"]="22.27"      # Application Gateway WAF_v2 base
    ["app_gateway_cu"]="8.76"         # Per Capacity Unit
    ["internal_lb"]="22.27"           # Internal Load Balancer Standard
    ["azure_firewall"]="694.50"      # Azure Firewall Standard (always-on)
    ["azure_bastion"]="87.60"        # Azure Bastion Standard
    ["ddos_protection"]="2943.84"     # DDoS Protection Plan
    ["public_ip"]="3.65"              # Standard Public IP
    ["key_vault_standard"]="0.03"     # Key Vault Standard per 10K ops
    ["key_vault_premium"]="1.00"      # Key Vault Premium per 10K ops + HSM
    ["log_analytics"]="2.30"          # Per GB ingested
    ["storage_hot"]="0.0208"          # Hot tier per GB
    ["data_transfer"]="0.087"         # Outbound data transfer per GB
)

print_header() {
    echo -e "${BLUE}"
    echo "╔══════════════════════════════════════════════════════╗"
    echo "║           Azure Landing Zone Cost Calculator         ║"
    echo "║                                                      ║"
    echo "║  Estimate monthly costs for your infrastructure      ║"
    echo "╚══════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

get_user_input() {
    local prompt="$1"
    local default="$2"
    local result

    if [[ -n "$default" ]]; then
        read -p "$(echo -e ${YELLOW}$prompt [${default}]: ${NC})" result
        result=${result:-$default}
    else
        read -p "$(echo -e ${YELLOW}$prompt: ${NC})" result
    fi

    echo "$result"
}

get_number_input() {
    local prompt="$1"
    local default="$2"
    local result

    while true; do
        result=$(get_user_input "$prompt" "$default")
        if [[ "$result" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
            echo "$result"
            break
        else
            echo -e "${RED}Please enter a valid number${NC}"
        fi
    done
}

calculate_vm_costs() {
    local vm_size="$1"
    local instance_count="$2"
    local monthly_hours=730  # Average hours per month

    if [[ -n "${VM_PRICING[$vm_size]}" ]]; then
        local monthly_cost_per_vm="${VM_PRICING[$vm_size]}"
        local total_cost=$(echo "$monthly_cost_per_vm * $instance_count" | bc -l)
        echo "$total_cost"
    else
        echo "0"
    fi
}

show_vm_options() {
    echo -e "${GREEN}Available VM Sizes:${NC}"
    echo "1. Standard_B2s   - 2 vCPU, 4GB RAM  (Development)"
    echo "2. Standard_B2ms  - 2 vCPU, 8GB RAM  (Development)"
    echo "3. Standard_D2s_v3 - 2 vCPU, 8GB RAM  (Production-ready)"
    echo "4. Standard_D4s_v3 - 4 vCPU, 16GB RAM (Staging/Production)"
    echo "5. Standard_D8s_v3 - 8 vCPU, 32GB RAM (Production)"
    echo ""
}

main() {
    print_header

    echo -e "${GREEN}Let's calculate your Azure Landing Zone costs!${NC}\n"

    # Environment selection
    echo -e "${BLUE}Environment Configuration${NC}"
    environment=$(get_user_input "Environment (dev/staging/prod)" "dev")
    region=$(get_user_input "Azure Region" "East US 2")

    # VM Scale Set Configuration
    echo -e "\n${BLUE}Virtual Machine Scale Sets${NC}"
    show_vm_options

    # Frontend VMSS
    frontend_vm_size=$(get_user_input "Frontend VM Size" "Standard_B2s")
    frontend_min_instances=$(get_number_input "Frontend Min Instances" "2")
    frontend_max_instances=$(get_number_input "Frontend Max Instances" "6")
    frontend_avg_instances=$(echo "($frontend_min_instances + $frontend_max_instances) / 2" | bc -l)

    # Backend VMSS
    backend_vm_size=$(get_user_input "Backend VM Size" "Standard_B2ms")
    backend_min_instances=$(get_number_input "Backend Min Instances" "2")
    backend_max_instances=$(get_number_input "Backend Max Instances" "6")
    backend_avg_instances=$(echo "($backend_min_instances + $backend_max_instances) / 2" | bc -l)

    # Application Gateway Configuration
    echo -e "\n${BLUE}Application Gateway Configuration${NC}"
    app_gw_min_cu=$(get_number_input "Min Capacity Units" "2")
    app_gw_max_cu=$(get_number_input "Max Capacity Units" "8")
    app_gw_avg_cu=$(echo "($app_gw_min_cu + $app_gw_max_cu) / 2" | bc -l)
    data_processing_gb=$(get_number_input "Expected data processing (GB/month)" "100")

    # Monitoring Configuration
    echo -e "\n${BLUE}Monitoring & Logging${NC}"
    log_ingestion_gb_day=$(get_number_input "Log Analytics ingestion (GB/day)" "5")
    storage_gb=$(get_number_input "Diagnostic storage (GB)" "100")
    data_transfer_gb=$(get_number_input "Outbound data transfer (GB/month)" "50")

    # Optional services
    echo -e "\n${BLUE}Optional Services${NC}"
    use_ddos=$(get_user_input "Include DDoS Protection? (y/n)" "y")
    use_premium_kv=$(get_user_input "Use Premium Key Vault? (y/n)" "n")
    defender_vms=$(get_number_input "VMs with Defender for Cloud" "$((${frontend_avg_instances%.*} + ${backend_avg_instances%.*}))")

    # Calculate costs
    echo -e "\n${BLUE}Calculating costs...${NC}\n"

    # Compute costs
    frontend_cost=$(calculate_vm_costs "$frontend_vm_size" "$frontend_avg_instances")
    backend_cost=$(calculate_vm_costs "$backend_vm_size" "$backend_avg_instances")
    total_compute=$(echo "$frontend_cost + $backend_cost" | bc -l)

    # Networking costs
    app_gw_base_cost="${FIXED_COSTS[app_gateway_base]}"
    app_gw_cu_cost=$(echo "${FIXED_COSTS[app_gateway_cu]} * $app_gw_avg_cu" | bc -l)
    app_gw_data_cost=$(echo "$data_processing_gb * 0.008" | bc -l)  # $0.008 per GB processed
    app_gw_total=$(echo "$app_gw_base_cost + $app_gw_cu_cost + $app_gw_data_cost" | bc -l)

    internal_lb_cost="${FIXED_COSTS[internal_lb]}"
    firewall_cost="${FIXED_COSTS[azure_firewall]}"
    bastion_cost="${FIXED_COSTS[azure_bastion]}"
    public_ip_cost=$(echo "${FIXED_COSTS[public_ip]} * 3" | bc -l)  # 3 public IPs

    ddos_cost="0"
    if [[ "$use_ddos" == "y" || "$use_ddos" == "yes" ]]; then
        ddos_cost="${FIXED_COSTS[ddos_protection]}"
    fi

    total_networking=$(echo "$app_gw_total + $internal_lb_cost + $firewall_cost + $bastion_cost + $public_ip_cost + $ddos_cost" | bc -l)

    # Security costs
    kv_cost="3"  # Base cost for standard operations
    if [[ "$use_premium_kv" == "y" || "$use_premium_kv" == "yes" ]]; then
        kv_cost="150"  # Premium Key Vault with HSM
    fi

    defender_cost=$(echo "$defender_vms * 15" | bc -l)  # $15 per VM per month
    total_security=$(echo "$kv_cost + $defender_cost" | bc -l)

    # Monitoring costs
    log_monthly_gb=$(echo "$log_ingestion_gb_day * 30" | bc -l)
    log_cost=$(echo "$log_monthly_gb * ${FIXED_COSTS[log_analytics]}" | bc -l)
    storage_cost=$(echo "$storage_gb * ${FIXED_COSTS[storage_hot]}" | bc -l)
    total_monitoring=$(echo "$log_cost + $storage_cost" | bc -l)

    # Data transfer costs
    transfer_cost="0"
    if (( $(echo "$data_transfer_gb > 100" | bc -l) )); then
        billable_gb=$(echo "$data_transfer_gb - 100" | bc -l)  # First 100 GB free
        transfer_cost=$(echo "$billable_gb * ${FIXED_COSTS[data_transfer]}" | bc -l)
    fi

    # Total cost
    total_monthly=$(echo "$total_compute + $total_networking + $total_security + $total_monitoring + $transfer_cost" | bc -l)
    total_annual=$(echo "$total_monthly * 12" | bc -l)

    # Display results
    echo -e "${GREEN}╔══════════════════════════════════════════════════════╗"
    echo -e "║                    COST BREAKDOWN                    ║"
    echo -e "╚══════════════════════════════════════════════════════╝${NC}"

    printf "Environment: %s | Region: %s\n\n" "$environment" "$region"

    echo -e "${YELLOW}COMPUTE SERVICES${NC}"
    printf "├─ Frontend VMSS (%s): %d instances @ \$%.2f/month\n" "$frontend_vm_size" "${frontend_avg_instances%.*}" "$frontend_cost"
    printf "├─ Backend VMSS  (%s): %d instances @ \$%.2f/month\n" "$backend_vm_size" "${backend_avg_instances%.*}" "$backend_cost"
    printf "└─ Compute Total: \$%.2f/month\n\n" "$total_compute"

    echo -e "${YELLOW}NETWORKING SERVICES${NC}"
    printf "├─ Application Gateway: \$%.2f/month (%.1f CU avg, %d GB data)\n" "$app_gw_total" "$app_gw_avg_cu" "$data_processing_gb"
    printf "├─ Internal Load Balancer: \$%.2f/month\n" "$internal_lb_cost"
    printf "├─ Azure Firewall: \$%.2f/month\n" "$firewall_cost"
    printf "├─ Azure Bastion: \$%.2f/month\n" "$bastion_cost"
    printf "├─ Public IPs (3x): \$%.2f/month\n" "$public_ip_cost"
    if [[ "$ddos_cost" != "0" ]]; then
        printf "├─ DDoS Protection: \$%.2f/month\n" "$ddos_cost"
    fi
    printf "└─ Networking Total: \$%.2f/month\n\n" "$total_networking"

    echo -e "${YELLOW}SECURITY SERVICES${NC}"
    printf "├─ Azure Key Vault: \$%.2f/month\n" "$kv_cost"
    printf "├─ Defender for Cloud (%d VMs): \$%.2f/month\n" "${defender_vms%.*}" "$defender_cost"
    printf "└─ Security Total: \$%.2f/month\n\n" "$total_security"

    echo -e "${YELLOW}MONITORING & STORAGE${NC}"
    printf "├─ Log Analytics (%.0f GB/month): \$%.2f/month\n" "$log_monthly_gb" "$log_cost"
    printf "├─ Diagnostic Storage (%d GB): \$%.2f/month\n" "${storage_gb%.*}" "$storage_cost"
    printf "└─ Monitoring Total: \$%.2f/month\n\n" "$total_monitoring"

    echo -e "${YELLOW}DATA TRANSFER${NC}"
    printf "└─ Outbound Transfer (%d GB): \$%.2f/month\n\n" "${data_transfer_gb%.*}" "$transfer_cost"

    echo -e "${GREEN}╔══════════════════════════════════════════════════════╗"
    printf "║ TOTAL MONTHLY COST: \$%.2f                         ║\n" "$total_monthly"
    printf "║ TOTAL ANNUAL COST:  \$%.2f                        ║\n" "$total_annual"
    echo -e "╚══════════════════════════════════════════════════════╝${NC}"

    # Cost optimization suggestions
    echo -e "\n${BLUE}💡 COST OPTIMIZATION SUGGESTIONS${NC}"

    if (( $(echo "$total_monthly > 1000" | bc -l) )); then
        echo -e "${YELLOW}• Consider Reserved Instances (save 30-72%)${NC}"
        savings_ri=$(echo "$total_compute * 0.4" | bc -l)
        printf "  Potential RI savings: \$%.2f/month\n" "$savings_ri"
    fi

    if [[ "$environment" == "dev" || "$environment" == "development" ]]; then
        echo -e "${YELLOW}• Implement auto-shutdown for development VMs${NC}"
        echo -e "${YELLOW}• Consider B-series burstable VMs for cost savings${NC}"
    fi

    if [[ "$ddos_cost" != "0" ]]; then
        echo -e "${YELLOW}• DDoS Protection can be shared across subscriptions${NC}"
        echo "  Consider splitting cost across multiple environments"
    fi

    if (( $(echo "$log_monthly_gb > 50" | bc -l) )); then
        echo -e "${YELLOW}• Optimize log collection and retention policies${NC}"
        echo "  Consider data collection rules and log filtering"
    fi

    # Save results to file
    results_file="cost-estimate-${environment}-$(date +%Y%m%d).txt"
    {
        echo "Azure Landing Zone Cost Estimate"
        echo "Generated: $(date)"
        echo "Environment: $environment"
        echo "Region: $region"
        echo ""
        echo "Monthly Cost Breakdown:"
        echo "- Compute: \$$(printf '%.2f' $total_compute)"
        echo "- Networking: \$$(printf '%.2f' $total_networking)"
        echo "- Security: \$$(printf '%.2f' $total_security)"
        echo "- Monitoring: \$$(printf '%.2f' $total_monitoring)"
        echo "- Data Transfer: \$$(printf '%.2f' $transfer_cost)"
        echo ""
        echo "Total Monthly: \$$(printf '%.2f' $total_monthly)"
        echo "Total Annual: \$$(printf '%.2f' $total_annual)"
    } > "$results_file"

    echo -e "\n${GREEN}📄 Results saved to: $results_file${NC}"
    echo -e "${BLUE}📊 Use Azure Pricing Calculator for official quotes: https://azure.microsoft.com/pricing/calculator/${NC}"
}

# Check if bc is installed
if ! command -v bc &> /dev/null; then
    echo -e "${RED}Error: 'bc' calculator is required but not installed.${NC}"
    echo "Please install it using:"
    echo "  Ubuntu/Debian: sudo apt-get install bc"
    echo "  CentOS/RHEL: sudo yum install bc"
    echo "  macOS: brew install bc"
    exit 1
fi

# Run the calculator
main "$@"