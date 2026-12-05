# The plan

In short: an old SQL Server 2014 server and its ASP.NET website move to Azure using Azure Catalyst, Modernize CLI, and the Microsoft SQL migration skills together.

Status: approved on December 4, 2026.

## What we build

We deploy one small "customer server" VM (`CONTOSO-SQL14`) running SQL Server 2014 Express and the Contoso Orders website on IIS, plus one appliance VM (`CONTOSO-APPL`) that runs only during discovery and migration. Modernize CLI runs directly on the presenter's PC. On the Azure target side, we provision Azure SQL Managed Instance and Azure App Service. The website source lives in `app/` and is mirrored into a private GitHub repository (`contoso-orders`) where Modernize CLI opens its pull request.

The network stays private throughout: neither VM has a public IP address, SQL Server accepts traffic only on the internal network, operators connect to the VMs through Azure Bastion, SQL Managed Instance sits on a private VNet, and the new App Service website requires a Microsoft Entra sign-in.

## The demo in 6 steps

1. Catalyst discovers the server, SQL Server instance, databases, and IIS website.
2. Modernize CLI scans the website code (`legacy-2014`).
3. The SQL skills select the target and migration method and build the prerequisite plan.
4. Modernize CLI updates the code for Entra Managed Identity, fixes vulnerable packages, opens a pull request, and deploys to App Service.
5. SQL skills check the prerequisite evidence for the Go decision, then Catalyst and Azure DMS offline migrate the databases and switch the website live.
6. The validation skill compares tables and row counts before and after cutover.

Catalyst observes and migrates production infrastructure and databases, Modernize CLI changes the website code, and the SQL skills handle target selection, prerequisite checks, and post-migration validation. Run `Reset` to rewind the demo between runs, and follow progress in the local cockpit ([04-cockpit.md](04-cockpit.md)).

## Decisions

| Topic | Choice | Reference |
|---|---|---|
| Subscription & resource group | Contoso environment, `FGI-CATALYSTDEMO` | - |
| Region | Sweden Central (lowest cost with small VM sizes) | [ADR 0001](adr/0001-region-sweden-central.md) |
| VM sizes | Smallest working B-series sizes | [ADR 0002](adr/0002-vm-sizes.md) |
| Network | Private VNets and private endpoints | [ADR 0003](adr/0003-private-network.md) |
| Target database | Azure SQL Managed Instance, free offer | [ADR 0004](adr/0004-sql-mi-free-offer.md) |
| Modernize CLI | Runs on the presenter's PC | [ADR 0005](adr/0005-modernize-on-pc.md) |
| Tenant governance | Followed rather than bypassed | [ADR 0006](adr/0006-tenant-governance.md) |
| Appliance VM | Runs without the Azure guest agent, like an on-premises server | [ADR 0007](adr/0007-appliance-without-azure-agent.md) |
| Azure sign-in | Device code only, stored in an isolated Azure CLI profile | - |
