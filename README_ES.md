# Zona de Aterrizaje de Azure con Terraform

Esta configuración de Terraform implementa una Zona de Aterrizaje de Azure integral siguiendo el [Marco Bien Arquitecturado de Microsoft Azure](https://learn.microsoft.com/es-es/azure/well-architected/pillars) y las mejores prácticas de Azure Landing Zone.

## Descripción General de la Arquitectura

La implementación sigue una **topología de red hub-spoke** con los siguientes componentes:

### Zona de Aterrizaje Hub (Suscripción de Plataforma Landing Zone)
- **Red Virtual Hub de Azure** - Punto central de conectividad
- **Azure Firewall** - Seguridad de red e inspección de tráfico
- **Azure Bastion** - Acceso seguro RDP/SSH a VMs
- **Gateway VPN/ExpressRoute** - Conectividad híbrida (subred preparada)
- **Zonas DNS Privadas** - Resolución DNS para servicios Private Link
- **Plan de Protección DDoS** - Protección a nivel de red

### Zona de Aterrizaje Spoke (Suscripción de Aplicación Landing Zone)
- **Red Virtual Spoke de Azure** - Red de cargas de trabajo de aplicación
- **Application Gateway + WAF** - Balanceador de carga de capa 7 con firewall de aplicaciones web
- **Conjuntos de Escalado de VM** - Recursos de cómputo redundantes por zonas
  - VMSS Frontend (servidores web) a través de 3 zonas de disponibilidad
  - VMSS Backend (servidores de aplicación) a través de 3 zonas de disponibilidad
- **Balanceador de Carga Interno** - Balanceo de carga de capa 4 para nivel backend
- **Grupos de Seguridad de Red** - Microsegmentación y reglas de seguridad

### Seguridad y Monitoreo
- **Azure Key Vault** - Gestión de secretos y certificados
- **Área de Trabajo de Log Analytics** - Registro y monitoreo centralizado
- **Application Insights** - Monitoreo de rendimiento de aplicaciones
- **Cuenta de Almacenamiento de Azure** - Registros de diagnóstico y almacenamiento de datos
- **Microsoft Defender para la Nube** - Gestión de postura de seguridad
- **Endpoints Privados** - Acceso seguro a servicios PaaS

## Pilares del Marco Bien Arquitecturado

### 🛡️ Seguridad
- Microsegmentación de red con NSGs
- Azure Firewall para seguridad a nivel de red
- Firewall de Aplicaciones Web (WAF) para protección de aplicaciones
- Endpoints privados para servicios PaaS
- Key Vault para gestión de secretos
- Integración con Microsoft Defender para la Nube
- Azure Bastion para acceso seguro a VMs

### 🚀 Confiabilidad
- Despliegues redundantes por zonas a través de 3 zonas de disponibilidad
- Autoescalado para Conjuntos de Escalado de VM
- Sondas de estado y monitoreo
- Balanceadores de carga redundantes (L4 y L7)
- Replicación de datos con almacenamiento ZRS

### ⚡ Eficiencia de Rendimiento
- Almacenamiento premium para VMs
- Application Gateway con autoescalado
- Balanceador de carga interno para tráfico backend
- Tamaños de VM optimizados según la carga de trabajo

### 💰 Optimización de Costos
- Autoescalado para ajustarse a la demanda
- SKUs de VM apropiados para cada nivel
- Optimización de almacenamiento con políticas de ciclo de vida
- Etiquetado de recursos para asignación de costos

### 🔧 Excelencia Operacional
- Infraestructura como Código con Terraform
- Monitoreo y alertas integrales
- Registro de diagnósticos para todos los recursos
- Despliegues y escalado automatizados

## Prerrequisitos

- [Terraform](https://terraform.io/downloads.html) >= 1.0
- [CLI de Azure](https://docs.microsoft.com/es-es/cli/azure/install-azure-cli) >= 2.40
- Suscripción de Azure con permisos apropiados

## Inicio Rápido

1. **Clonar y configurar**:
   ```bash
   git clone <url-del-repositorio>
   cd azure-landing-zone
   cp terraform.tfvars.example terraform.tfvars
   ```

2. **Editar terraform.tfvars** con sus valores específicos:
   ```hcl
   project_name = "su-proyecto"
   environment  = "dev"
   location     = "East US 2"
   ```

3. **Iniciar sesión en Azure**:
   ```bash
   az login
   az account set --subscription "su-id-de-suscripción"
   ```

4. **Desplegar la infraestructura**:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Configuración

### Variables Clave

| Variable | Descripción | Por Defecto | Requerida |
|----------|-------------|-------------|-----------|
| `project_name` | Nombre del proyecto para nomenclatura de recursos | `azlz` | No |
| `environment` | Entorno (dev, staging, prod) | `dev` | No |
| `location` | Región de Azure | `East US 2` | No |
| `hub_vnet_address_space` | Bloques CIDR de VNet Hub | `["10.0.0.0/16"]` | No |
| `spoke_vnet_address_space` | Bloques CIDR de VNet Spoke | `["10.1.0.0/16"]` | No |
| `vmss_frontend_capacity` | Capacidad inicial de VMSS Frontend | `3` | No |
| `vmss_backend_capacity` | Capacidad inicial de VMSS Backend | `3` | No |
| `enable_ddos_protection` | Habilitar protección DDoS | `true` | No |
| `enable_private_endpoints` | Habilitar endpoints privados | `true` | No |

### Diseño de Red

```
Hub VNet (10.0.0.0/16)
├── GatewaySubnet (10.0.255.0/27)
├── AzureBastionSubnet (10.0.254.0/27)
├── AzureFirewallSubnet (10.0.253.0/26)
└── Servicios Compartidos (10.0.1.0/24)

Spoke VNet (10.1.0.0/16)
├── Application Gateway (10.1.0.0/24)
├── Nivel Frontend (10.1.1.0/24)
├── Nivel Backend (10.1.2.0/24)
├── LB Interno (10.1.3.0/28)
└── Endpoints Privados (10.1.4.0/24)
```

## Salidas del Despliegue

Después del despliegue exitoso, recibirá:

- Dirección IP pública de Application Gateway
- FQDN de Azure Bastion para acceso seguro
- URI de Key Vault para gestión de secretos
- Detalles del área de trabajo de Log Analytics
- Próximos pasos para configuración

## Escalado y Gestión

### Autoescalado
- Frontend VMSS: escala de 2-20 instancias basado en uso de CPU
- Backend VMSS: escala de 2-20 instancias basado en uso de CPU
- Application Gateway: escala de 2-10 unidades de capacidad basado en tráfico

### Monitoreo
- Todos los recursos envían diagnósticos a Log Analytics
- Métricas de rendimiento y sondas de estado
- Alertas personalizadas para uso alto de CPU
- Eventos de seguridad y registros de auditoría

### Acceso de Seguridad
- VMs accesibles solo a través de Azure Bastion
- Aplicación accesible a través de Application Gateway
- Todos los servicios PaaS usan endpoints privados
- Tráfico de red inspeccionado por Azure Firewall

## Mantenimiento

### Actualizaciones
- VMs configuradas para actualizaciones automáticas de seguridad
- Actualizaciones de infraestructura a través de Terraform
- Despliegues de aplicaciones a través de pipelines CI/CD

### Respaldo
- Conjuntos de escalado de VM usan discos administrados con políticas de instantáneas
- Key Vault con eliminación suave y protección de purga
- Cuentas de almacenamiento con versionado y retención

## Solución de Problemas

### Problemas Comunes

1. **El despliegue falla por conflictos de nomenclatura**:
   - Se agrega sufijo aleatorio a recursos globalmente únicos
   - Verificar portal de Azure para recursos existentes

2. **Problemas de conectividad de red**:
   - Verificar reglas de NSG y tablas de enrutamiento
   - Verificar reglas de Azure Firewall
   - Confirmar estado de emparejamiento de VNet

3. **Problemas de estado de Conjunto de Escalado de VM**:
   - Revisar sondas de estado de aplicación
   - Verificar scripts de inicio de VM en `/var/log/cloud-init.log`
   - Verificar estado del pool backend del balanceador de carga

### Comandos de Depuración

```bash
# Verificar estado de Terraform
terraform show
terraform state list

# Depuración de CLI de Azure
az network vnet list --query "[].{Name:name, ResourceGroup:resourceGroup}"
az vmss list --query "[].{Name:name, ResourceGroup:resourceGroup, Capacity:sku.capacity}"
```

## Estimación de Costos

Desglose integral de costos para diferentes entornos:

| Entorno | Costo Mensual (USD) | Costo Anual (USD) | Características Clave |
|-------------|-------------------|-------------------|---------------------|
| **Desarrollo** | $585 - $925 | $7,020 - $11,100 | VMs pequeñas, servicios compartidos, monitoreo básico |
| **Staging** | $1,075 - $1,685 | $12,900 - $20,220 | VMs medianas, escalado moderado, monitoreo mejorado |
| **Producción** | $3,230 - $8,770 | $38,760 - $105,240 | VMs grandes, alta disponibilidad, características premium |

*Las estimaciones incluyen todos los componentes de infraestructura. Los costos varían según el uso real, región y estrategias de optimización.*

### 📊 Análisis Detallado de Costos

- **[COST_BREAKDOWN.md](./COST_BREAKDOWN.md)** - Análisis completo de costos con estrategias de optimización
- **[COST_COMPARISON.csv](./COST_COMPARISON.csv)** - Comparación detallada de costos servicio por servicio
- **[scripts/cost-calculator.sh](./scripts/cost-calculator.sh)** - Herramienta interactiva de estimación de costos

### 💡 Optimización de Costos

Oportunidades clave de ahorro:
- **Instancias Reservadas**: Ahorre 30-72% en cargas de trabajo predecibles
- **Azure Hybrid Benefit**: Ahorre hasta 40% en VMs de Windows
- **Autoescalado**: Optimice el uso de recursos según la demanda
- **VMs Spot**: Ahorre hasta 90% en cargas de trabajo de desarrollo/pruebas

Ejecutar la calculadora interactiva de costos:
```bash
./scripts/cost-calculator.sh
```

## Soporte

Para problemas y preguntas:
1. Verificar la sección de solución de problemas
2. Revisar documentación de Azure
3. Abrir un issue en este repositorio
4. Contactar a su equipo de soporte de Azure

## Licencia

Este proyecto está licenciado bajo la Licencia MIT - vea el archivo LICENSE para detalles.

---

Construido con ❤️ siguiendo los principios del Marco Bien Arquitecturado de Azure