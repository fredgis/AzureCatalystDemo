# Architecture

In short: two connected networks. One plays the customer's datacenter, the other the Azure target. Nothing is exposed to the Internet, except the new website, which requires a Microsoft Entra sign-in.

## Before, during, after

| Before | After |
|---|---|
| ![Before](media/architecture-before.svg) | ![After](media/architecture-after.svg) |

During the migration, step by step (the numbers are the 6 steps of the demo):

![During the migration](media/architecture-during.svg)

## Network overview

```mermaid
flowchart LR
  subgraph onprem["Customer network (simulated on-premises)"]
    SRV["CONTOSO-SQL14<br/>SQL Server 2014 Express<br/>IIS + Contoso Orders"]
    APL["CONTOSO-APPL<br/>Catalyst appliance"]
  end
  subgraph azure["Azure network (target)"]
    MI["SQL Managed Instance<br/>free offer, private"]
    APP["App Service<br/>Contoso Orders"]
    ST["Storage<br/>private endpoint"]
  end
  APL -- "WinRM, SQL" --> SRV
  onprem <-. "peering (= customer VPN)" .-> azure
  APP -- "private" --> MI
  SRV -- "backups, private" --> ST
  MI -- "restore, private" --> ST
  APL -- "outbound HTTPS" --> CAT["Azure Catalyst<br/>(portal)"]
  PC["Presenter's PC<br/>Copilot CLI, Modernize CLI, cockpit"] -- "Bastion" --> onprem
  PC --> CAT
  PC -- "HTTPS, Entra sign-in" --> APP
```

## Resources

| Resource | Role | Size, cost |
|---|---|---|
| VM `CONTOSO-SQL14` | The customer's server: Windows Server 2019, SQL Server 2014 SP3 Express, IIS, the website | Standard_B2ls_v2 (2 vCPU, 4 GB), 64 GB disk |
| VM `CONTOSO-APPL` | The Catalyst appliance: Windows Server 2022 | Standard_B4s_v2 (4 vCPU, 16 GB). Microsoft recommends 8 vCPU and 32 GB: we scale up only if it blocks |
| SQL Managed Instance | The target database | General Purpose, 4 vCores, free offer (720 vCore-hours per month for 12 months) |
| App Service | The target website | B1 Windows plan, integrated with the Azure network, Microsoft Entra sign-in |
| App registration `Contoso Orders (FGI-CATALYSTDEMO)` | The website sign-in, tenant accounts only | Free, no secret |
| Storage account | Backups for the migration | Standard LRS, Microsoft Entra only, reached through a private endpoint |
| Bastion Developer | Access to the VMs without a public IP address | Free |
| Azure Catalyst project | Discovery, assessment, migration waves | Free |
| GitHub repository `contoso-orders` | The website code, like the customer's repository. The Modernize CLI opens its pull request there | Private, free |

## What keeps the cost low

- **VMs**: the smallest possible sizes, shut down automatically every evening, and on demand with the `Stop` phase.
- **SQL Managed Instance**: free offer, with a weekday run schedule.
- **VM Internet access**: the free default outbound access, instead of a NAT gateway billed by the hour.
- **Bastion**: the free Developer SKU.
- **No public IP address**, and no developer VM: the Modernize CLI runs on the PC.
- **No Key Vault**: passwords are encrypted on the presenter's PC (see [ADR 0006](adr/0006-tenant-governance.md)).

## Access

| Who | To what | How |
|---|---|---|
| Presenter | VMs | Bastion Developer, in the portal |
| Appliance | Customer's server | Internal network: WinRM 5985/5986 and SQL 1433 |
| Appliance | Azure Catalyst | Outbound HTTPS |
| Appliance | Key Vault created by Catalyst | Private endpoint in the customer network |
| Website on App Service | SQL Managed Instance | Network integration, private connection |
| Customer's server, SQL MI | Backup storage | Private endpoint |
| Presenter | New website | HTTPS, Microsoft Entra sign-in with a tenant account |
| Scripts on the PC | New website status (`/Home/Health`) and files (Kudu) | Anonymous status; Kudu with a Microsoft Entra token |
| Scripts on the PC | Inside the customer server | Run Command, no inbound network access |
| Scripts on the PC | Appliance | Checked from the customer server and from Catalyst: the appliance has no Azure agent ([ADR 0007](adr/0007-appliance-without-azure-agent.md)) |
