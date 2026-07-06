# Flexible Azure Landing Zone (Bicep-Based)

## Overview

This repository provides a **flexible Azure Landing Zone** built using Bicep, designed to help organizations rapidly establish a secure, scalable, and cost‑effective Azure foundation.

This solution follows a **modular and configurable design**, enabling customers to:

- Deploy a **minimal viable landing zone** quickly  
- Enable advanced capabilities **only when needed**  
- Avoid unnecessary cost and over‑engineering at initial stages  

This makes the solution ideal for **PoCs, and phased enterprise adoption**.

---

## Architecture

The solution implements a **Hub-and-Spoke network topology**, a recommended Azure architecture pattern for scalability and security.

### 🔹 Hub Network (Shared Infrastructure)

The Hub Virtual Network acts as the **central connectivity layer**, hosting shared infrastructure services.

It provides:
- Controlled network routing
- Centralized connectivity
- Optional shared security services

Optional hub components include:
- Azure Firewall (centralized network security)
- Azure Bastion (secure VM access without public IP)
- VPN Gateway (hybrid connectivity)
- Private DNS (for private endpoint resolution)

---

### 🔹 Spoke Networks (Application Workloads)

Spoke networks represent **application environments**, such as:

- Development
- Testing
- Production

Each spoke includes structured subnets:

- Frontend subnet  
- Application subnet  
- Database subnet  
- Management subnet  
- Private Endpoints subnet  

Spokes are connected to the hub using **VNet Peering**.

---

### 🔹 Platform Services (Optional)

Depending on deployment choices, the landing zone can include:

- Log Analytics (Monitoring and diagnostics)
- Key Vault (Secrets and key management)
- NAT Gateway (Outbound connectivity control)

---

## Key Features

### ✅ Flexible Deployment

- No mandatory components  
- All major services are optional  
- Default values provided for quick deployment  

---

### ✅ Cost Optimization

- Expensive services are disabled by default  
- Pay only for what you enable  
- Suitable for small and incremental deployments  

---

### ✅ Modular Design

- Separate modules for networking, security, and monitoring  
- Easy to extend and customize  
- Reusable across multiple environments  

---

### ✅ Secure by Design

- Subnet-level segmentation  
- NSG-based traffic control  
- Support for private connectivity  
- Optional enterprise security layers  

---

## What Gets Deployed (Minimal Setup)

With default parameters, the deployment creates:

- Hub Resource Group  
- Hub Virtual Network  
- One Spoke Virtual Network  
- Subnets in spoke  
- Network Security Groups (NSGs)  
- VNet Peering (Hub ↔ Spoke)  

This provides a clean, isolated foundation for workloads.

---

## Optional Features (User-Controlled)

The following features can be enabled during deployment:

| Feature | Description |
|--------|------------|
| Azure Firewall | Centralized network security |
| Bastion | Secure remote access without public IP |
| VPN Gateway | Hybrid connectivity to on-premises |
| NAT Gateway | Controlled outbound internet traffic |
| Monitoring | Log Analytics workspace |
| Key Vault | Secure storage for secrets |

---

## Deployment Options

### 🔹 Option 1 — Azure Portal (Recommended)

This is the simplest and most user-friendly approach.

1. Open **Azure Portal**  
2. Search for:  
   `Deploy a custom template`  
3. Select:  
   `Build your own template in the editor`  
4. Upload the file:  
   `main.json`  
5. Provide required inputs:  
   - Prefix  
   - Region  
   - CIDR ranges  
   - Enable / disable features (Firewall, Bastion, etc.)  
6. Click:  
   `Review + Create → Create`  

✅ This provides a guided GUI experience.

---

### 🔹 Option 2 — Azure CLI (Advanced Users)

```bash
az deployment sub validate \
  --location eastus \
  --template-file ./main.bicep \
  --parameters ./samples/minimal.parameters.json

az deployment sub what-if \
  --location eastus \
  --template-file ./main.bicep \
  --parameters ./samples/minimal.parameters.json

az deployment sub create \
  --name landingzone-$(date +%Y%m%d%H%M%S) \
  --location eastus \
  --template-file ./main.bicep \
  --parameters ./samples/minimal.parameters.json
``
----

----
**## Disclaimer 
This sample is provided as a reference implementation.
Review networking, security, governance, and compliance requirements before production use**

-----
