---
page_type: sample
languages:
- bicep
- json
- azdeveloper
products:
- azure
- azure-resource-manager
- azure-virtual-network
name: Flexible Azure Landing Zone (Bicep-Based)
urlFragment: azure-landingzone-setup
description: Deploy a modular Azure landing zone using Bicep with hub-spoke networking, optional security controls, monitoring and scalable architecture.
---
<!-- YAML front-matter schema: https://review.learn.microsoft.com/en-us/help/contribute/samples/process/onboarding?branch=main#supported-metadata-fields-for-readmemd -->

# Flexible Azure Landing Zone (Bicep-Based)

## Overview

This repository provides a flexible Azure Landing Zone built using Bicep, designed to help organizations rapidly establish a secure, scalable, and cost-effective Azure foundation.

The solution follows a modular and configurable design, enabling customers to:

- Deploy a minimal viable landing zone quickly
- Enable advanced capabilities only when needed
- Avoid unnecessary cost and over-engineering at initial stages
- Scale progressively as Azure adoption matures

This makes the solution ideal for SME customers, proof-of-concept environments, pilot projects, migration engagements, and phased enterprise adoption.

The current implementation includes a Hub network, Production and Non-Production spoke environments, optional security services, optional monitoring, and automated VNet peering between environments.

### Scope

This template deploys the **network foundation** — a hub-and-spoke topology within a **single subscription**.

It is deliberately not a full Cloud Adoption Framework (CAF) Azure landing zone. A CAF [Azure landing zone](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/) is a multi-subscription architecture that also covers management group hierarchy, Azure Policy driven governance, identity, and separate platform subscriptions for management, identity and connectivity. If you need that, use the official accelerator: [Azure/ALZ-Bicep](https://github.com/Azure/ALZ-Bicep).

This template targets the step before that. It suits organizations that:

- Operate in a single subscription today
- Do not yet have tenant-level rights to create management groups or assign policy
- Need a segmented, peered network foundation quickly and at low cost
- Want to grow into the full CAF architecture later without rebuilding their network

Of the CAF landing zone design areas, this template addresses **network topology and connectivity**, and part of **security** through per-subnet network security groups. The remaining design areas are out of scope. See [Roadmap](#roadmap).

---

## Architecture

The solution implements a Hub-and-Spoke network topology, a recommended Azure architecture pattern for scalability, security, and centralized management.

### Hub Network (Shared Infrastructure)

The Hub Virtual Network acts as the central connectivity layer and hosts shared services.

It provides:

- Centralized connectivity
- Network routing
- Security controls
- Shared platform services

Optional hub components include:

- Azure Firewall
- Azure Bastion
- VPN Gateway

---

### Production and Non-Production Spokes

By default, the solution deploys dedicated Production and Non-Production spoke networks.

Each spoke contains:

- Frontend subnet
- Application subnet
- Database subnet
- Management subnet
- Private Endpoint subnet

The spokes are connected to the Hub using VNet Peering.

Additional spoke environments can be added through configuration to support specific business units, applications, development environments, or testing environments.

---

### Platform Services (Optional)

The landing zone supports the following optional shared services:

- Log Analytics Workspace
- NAT Gateway

---

## Key Features

### Flexible Deployment

- No mandatory advanced services
- Parameter-driven configuration
- Easy to customize
- Suitable for small and large deployments

---

### Cost Optimization

- Expensive services are disabled by default
- Deploy only the components required
- Scale services as customer maturity increases

---

### Modular Design

- Separate networking modules
- Separate monitoring modules
- Separate security modules
- Easy to extend and reuse

---

### Secure by Design

- Network segmentation across hub and spokes
- NSG-based traffic controls on every spoke subnet
- Optional Firewall
- Optional Bastion
- Optional VPN Gateway
- Dedicated private endpoint subnet in each spoke

---

## What Gets Deployed

### Minimal Setup (Default Configuration)

With default parameters, the deployment creates:

- Connectivity resource group
- Hub virtual network with an Azure DNS subnet and a management subnet
- Production spoke resource group and virtual network
- Non-production spoke resource group and virtual network
- Frontend, application, database, management and private endpoint subnets in each spoke
- A network security group for every spoke subnet (10 in total)
- Hub to spoke and spoke to hub virtual network peering

That is 3 resource groups, 3 virtual networks, 10 network security groups and 4 peerings.

This provides a scalable landing zone foundation suitable for both production and non-production workloads.

---

### Full Deployment (All Optional Features Enabled)

When all optional features are enabled, the deployment creates:

#### Connectivity Layer

- Hub Resource Group
- Hub Virtual Network
- Azure Firewall
- Azure Bastion
- VPN Gateway
- Public IPs required for Firewall, Bastion, and VPN Gateway
- Gateway Transit enabled for spoke connectivity

#### Workload Layer

- Production Spoke Virtual Network
- Non-Production Spoke Virtual Network
- Frontend subnets
- Application subnets
- Database subnets
- Management subnets
- Private Endpoint subnets
- Network Security Groups (NSGs)
- NAT Gateway
- Full Hub to spoke VNet peering

#### Platform Services

- Log Analytics Workspace in a dedicated monitoring resource group

This configuration provides a hub-and-spoke landing zone with centralized networking, optional perimeter security, monitoring, and workload isolation.

---

## Optional Features

| Feature | Parameter | Description |
|----------|-----------|-------------|
| Azure Firewall | `enableFirewall` | Centralized network security in the hub |
| Azure Bastion | `enableBastion` | Secure VM access without public IPs |
| VPN Gateway | `enableVpnGateway` | Hybrid connectivity, and enables gateway transit on the peerings |
| NAT Gateway | `enableNatGateway` | Controlled outbound internet traffic from the spokes |
| Monitoring | `enableMonitoring` | Log Analytics workspace |
| Private endpoint subnet | `enablePrivateEndpoints` | Dedicated subnet and NSG per spoke (enabled by default) |

---

## Prerequisites

You need an Azure subscription and one of the tool sets below, depending on how you deploy.

| Requirement | Needed for | Notes |
| :---------- | :--------- | :---- |
| An Azure subscription | All options | [Create one for free](https://azure.microsoft.com/free/) |
| **Owner** or **Contributor** + **User Access Administrator** on the subscription | All options | The template creates resource groups at subscription scope |
| [Azure Developer CLI (`azd`)](https://learn.microsoft.com/azure/developer/azure-developer-cli/install-azd) 1.5.0 or later | Option 1 | Installs Bicep automatically |
| [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) 2.50.0 or later | Option 3 | Run `az bicep install` if Bicep is not already present |
| [Git](https://git-scm.com/downloads) | Cloning the repository | Not required when using `azd init` |

No prior networking resources are required. The template creates its own virtual networks, subnets and peerings.

Sign in before deploying:

```bash
azd auth login          # Option 1
az login                # Option 3
```

Nothing needs to be installed locally for Option 2, which runs entirely in the Azure portal.

---

## Project Structure

```
azure.yaml                       azd project definition
infra/
  main.bicep                     subscription scope entry point
  main.json                      compiled ARM template, used by the portal option
  main.parameters.json           azd parameter bindings
  modules/                       hub, spoke, peering, monitoring modules
samples/
  minimal.parameters.json        default, low cost deployment
  full-enterprise.parameters.json  all optional components enabled
architecture/                    architecture diagram
```

---

## Deployment Options

### Option 1 – Azure Developer CLI (Fastest)

Deploy the entire landing zone with a single command using the [Azure Developer CLI](https://learn.microsoft.com/azure/developer/azure-developer-cli/overview):

```bash
azd init -t durga533/azure-landingzone-setup
azd up
```

`azd` prompts for an environment name, subscription and region, then provisions everything at subscription scope.

Change the resource name prefix before deploying:

```bash
azd env set ALZ_PREFIX contoso
```

Preview changes without deploying:

```bash
azd provision --preview
```

Remove everything:

```bash
azd down
```

### Option 2 – Azure Portal

1. Open Azure Portal
2. Search for:
   ```
   Deploy a custom template
   ```
3. Select:
   ```
   Build your own template in the editor
   ```
4. Upload:
   ```
   infra/main.json
   ```
5. Provide the required parameters
6. Select:
   ```
   Review + Create
   ```
7. Deploy the landing zone

This method provides a simple GUI-driven deployment experience.

---

### Option 3 – Azure CLI

Validate deployment:

```bash
az deployment sub validate \
  --location eastus \
  --template-file ./infra/main.bicep \
  --parameters ./samples/minimal.parameters.json
```

Preview deployment:

```bash
az deployment sub what-if \
  --location eastus \
  --template-file ./infra/main.bicep \
  --parameters ./samples/minimal.parameters.json
```

Deploy landing zone:

```bash
az deployment sub create \
  --name landingzone-$(date +%Y%m%d%H%M%S) \
  --location eastus \
  --template-file ./infra/main.bicep \
  --parameters ./samples/minimal.parameters.json
```

---

## Configuration Flexibility

The deployment can be customized through parameters to:

- Modify CIDR ranges
- Add or remove spoke environments
- Enable or disable the optional components listed above
- Customize networking components
- Adjust resource naming conventions through the `prefix` parameter

All optional services can be enabled later without redesigning the landing zone.

---

## Cost Considerations

### Important

Deploying Azure resources incurs charges within your Azure subscription.

Customers should carefully review the selected options before deployment.

The following services typically contribute significant recurring costs:

- Azure Firewall
- Azure Bastion
- VPN Gateway
- NAT Gateway
- Log Analytics

The default deployment is intentionally designed to provide a lightweight starting point. Customers are encouraged to validate costs using the Azure Pricing Calculator and enable additional services only when required.

Before deploying into production environments:

- Review estimated monthly costs
- Validate architecture requirements
- Confirm compliance and governance requirements
- Use `what-if` deployments to understand proposed changes

---

## Recommended Use Cases

This network foundation is suitable for:

- Azure proofs of concept and pilot projects
- SME and SMB customers operating in a single subscription
- Migration staging environments
- Disaster recovery environments
- Application modernization projects
- Teams that need a segmented network quickly, and will adopt the full CAF landing zone architecture later

---

## Roadmap

The following are not deployed by the current template. Starter modules for some of these are present in `infra/modules/` but are not yet wired into `infra/main.bicep`:

- Key Vault with RBAC administration (`infra/modules/security.bicep`)
- Azure Policy assignments (`infra/modules/policyAssignments.bicep`)
- Private DNS zones and virtual network links
- DDoS Network Protection
- Management group hierarchy
- Defender for Cloud integration
- Centralized logging standards and diagnostic settings

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

---

## Disclaimer

This repository is provided as a reference implementation and deployment accelerator.

Customers should review networking, governance, security, compliance, and operational requirements prior to production deployment.

This solution is intended to provide a flexible foundation that can be adapted to organizational standards and requirements.

---

## Contributing

This project welcomes contributions and suggestions. See [CONTRIBUTING.md](CONTRIBUTING.md) for details.

## License

Licensed under the [MIT License](LICENSE).

## Trademarks

This project may contain trademarks or logos for projects, products, or services. Authorized use of Microsoft trademarks or logos is subject to and must follow [Microsoft's Trademark & Brand Guidelines](https://www.microsoft.com/legal/intellectualproperty/trademarks/usage/general). Use of Microsoft trademarks or logos in modified versions of this project must not cause confusion or imply Microsoft sponsorship. Any use of third-party trademarks or logos is subject to those third-party's policies.
