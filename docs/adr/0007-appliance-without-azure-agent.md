# ADR 0007: the appliance VM runs without the Azure guest agent

In short: on an Azure VM, the appliance installer turns off the Azure guest agent on purpose. We keep it that way and manage this VM like an on-premises machine.

## Context

When the appliance installer detects an Azure VM, it:
- stops and disables the Azure guest agent (`WindowsAzureGuestAgent`);
- blocks the instance metadata endpoint (`169.254.169.254`) in the Windows firewall.

This makes the appliance behave like an on-premises machine. As a side effect, Run Command and VM extensions stop working on this VM, and the portal shows the agent as "not ready".

## Decision

- **Keep the installer behavior**: we do not turn the agent back on.
- **Installation**: the `Appliance` phase starts the installer through Run Command without waiting, then follows the progress from the customer server, which checks that the configuration manager listens on port 44368.
- **Checks afterwards**: the installation is checked from the customer server, and the registration is read from Catalyst (appliance heartbeat).
- **Registration and discovery**: driven from the customer server through the configuration manager ([ADR 0009](0009-catalyst-by-script.md)). Bastion, which does not need the agent, stays for troubleshooting.
- **Created once**: the `Infra` phase creates the appliance VM but never redeploys it, because any VM update would wait for the agent. Its size in `config/settings.json` only applies at creation.
- **No Run Command cleanup**: the installation Run Command never reports back and ends on its own timeout. Deleting it would also wait for the agent.

## Consequences

- **Realism**: like a customer machine, the appliance has no Azure agent.
- **Portal**: the VM shows "VM agent not ready". This is expected.
- **Start, stop, auto-shutdown**: still work, they do not need the agent.
- **Reinstallation**: from a Bastion session, with `C:\Install\AzureMigrateInstaller\AzureMigrateInstaller.ps1 -Scenario Physical -Cloud Public -PrivateEndpoint:$false`.
