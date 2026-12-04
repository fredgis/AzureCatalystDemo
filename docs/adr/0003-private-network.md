# ADR 0003: a private network, like at a customer

In short: no public IP address on the VMs, SQL only on the internal network, access through Bastion.

## Context

The demo must look like a real customer: their server and their database are not exposed to the Internet.

## Decision

- **VMs**: no public IP address. The NSGs deny all inbound traffic from the Internet.
- **Appliance**: only the appliance can reach the server, with WinRM (5985 and 5986) and SQL (1433).
- **Human access**: through **Bastion Developer**, free. It comes from the Azure platform address 168.63.129.16, allowed on RDP by the NSGs. The tenant governance deletes that rule from time to time; the `Start` phase puts it back.
- **VM Internet access**: the free default outbound access, like a customer proxy, rather than a NAT gateway billed by the hour.
- **SQL Managed Instance**: no public endpoint, Microsoft Entra authentication only.
- **Storage**: reached through a private endpoint only.
- **App Service**: connected to the Azure network. Every page requires a Microsoft Entra sign-in with a tenant account (App Service authentication), except the anonymous `/Home/Health` status read by the scripts. Before the switch-over, the website shows a "coming soon" page.
- **No IP filtering on App Service**: the presenter's traffic to Azure can leave through a corporate VPN, with an address that changes and cannot be known in advance.

## Consequences

- **Old website**: to see it, open a Bastion session on the VM.
- **Validation**: the `validate-post-migration-data` skill runs on the source VM, because it requires Windows authentication to SQL 2014.
- **Scripts**: they act inside the VMs with Run Command, which needs no inbound network access.
- **NAT gateway**: if the default outbound access were blocked, we would add a NAT gateway. It costs about €1 per day.
