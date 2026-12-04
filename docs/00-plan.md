# The plan

In short: an old SQL Server 2014 server and its website move to Azure. Azure Catalyst, the Modernize CLI and the Microsoft SQL plugin skills work together from end to end.

Status: approved on December 4, 2026.

## What we build

- **A "customer server" VM**, as small as possible: SQL Server 2014 and a small website, "Contoso Orders", that reads the database.
- **An "appliance" VM**: the machine that lets Catalyst see this server. It only runs during discovery and migration.
- **No other VM**: the Modernize CLI runs on the presenter's PC.
- **The target in Azure**: SQL Managed Instance for the database, App Service for the website.
- **The website code**: kept in `app/`, and published to its own private GitHub repository, `contoso-orders`, like a customer's repository. The Modernize CLI works on that repository and opens a pull request.

**Everything is private, like at a customer:**
- No public IP address on the VMs.
- SQL Server can only be reached from the internal network.
- The VMs are reached through Azure Bastion.
- On the Azure side, SQL Managed Instance stays on the private network, and the new website is only open to the presenter's PC.

## The demo in 6 steps

1. **Catalyst discovers** the server, the database and the website.
2. **Catalyst reads the website code**, with the Modernize CLI.
3. **The SQL skills** choose where the database goes and list what must be prepared.
4. **The Modernize CLI** adapts the code and deploys the website to App Service.
5. **Catalyst migrates the database** to SQL Managed Instance, then the website switches over.
6. **The validation skill** checks that the data is the same before and after.

**Who does what**: Catalyst sees and migrates the database, the Modernize CLI takes care of the website code, the skills decide and check.

**To replay**: a Reset puts everything back in the starting state.

**To follow along**: a local web page, see [04-cockpit.md](04-cockpit.md).

## Decisions

- **Subscription**: the Contoso environment one, resource group `FGI-CATALYSTDEMO`.
- **Region**: Sweden Central, the cheapest one with small VM sizes ([ADR 0001](adr/0001-region-sweden-central.md)).
- **Sizes**: the smallest possible VMs ([ADR 0002](adr/0002-vm-sizes.md)).
- **Network**: everything is private ([ADR 0003](adr/0003-private-network.md)).
- **Target database**: SQL Managed Instance, free offer ([ADR 0004](adr/0004-sql-mi-free-offer.md)).
- **Modernize CLI**: runs on the presenter's PC ([ADR 0005](adr/0005-modernize-on-pc.md)).
- **Tenant governance**: followed, never bypassed ([ADR 0006](adr/0006-tenant-governance.md)).
- **Appliance VM**: runs without the Azure guest agent, like an on-premises machine ([ADR 0007](adr/0007-appliance-without-azure-agent.md)).
- **Sign-in**: device code only. The token is kept in an isolated Azure CLI profile.
