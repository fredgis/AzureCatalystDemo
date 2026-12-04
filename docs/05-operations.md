# Operations

In short: a single script, `scripts/demo.ps1`, split into phases. Every phase can be run again safely.

## Prerequisites on the PC

- PowerShell 7, Azure CLI, Bicep, Git, GitHub CLI, Node.js (cockpit).
- Copilot CLI with the `microsoft-sql-migration` plugin.
- For steps 2 and 4: the Modernize CLI and the Visual Studio Build Tools (web build tools, .NET Framework 4.7.2 targeting pack).
- A `.env` file copied from `.env.example`.

## Sign-in

- **Method**: device code only. The script shows a link and a code.
- **Token**: kept in the isolated Azure CLI profile `AZURE_CONFIG_DIR`, so re-runs ask for nothing while it is valid.

## Phases

| Phase | What it does |
|---|---|
| `Bootstrap` | Checks the sign-in, registers the resource providers, creates the resource group |
| `Infra` | Deploys the network, the private storage, App Service, Bastion, SQL MI and the VMs |
| `Source` | Installs SQL Server 2014, IIS, the databases, the discovery accounts and the activity generator on the customer's server |
| `App` | Deploys the original website to IIS on the customer's server (as in 2014, IIS compiles the source code on the first visit), and publishes the code to the private GitHub repository `contoso-orders`, cloned next to this repository |
| `Catalyst` | Creates the Catalyst project and its tools, the discovery sites, the assessment project, the appliance Key Vault and the appliance key ([ADR 0009](adr/0009-catalyst-by-script.md)) |
| `Appliance` | Installs the Catalyst appliance on its VM, gives it a private path to its Key Vault, then registers it and starts discovery from the customer server: one device-code sign-in. The installer turns off the Azure agent of that VM on purpose ([ADR 0007](adr/0007-appliance-without-azure-agent.md)) |
| `Status` | Checks everything and writes the state read by the cockpit. With `-Deep`, it also looks inside the VMs |
| `Start` / `Stop` | Starts or stops the VMs and SQL MI, to pay only while in use |
| `Deploy` | Builds the branch checked out in `contoso-orders` (normally the modernized one) with MSBuild and publishes it to App Service with a Microsoft Entra token. Keeps the "coming soon" page until the cutover |
| `Freeze` | Starts the planned downtime on the customer server: maintenance page, background activity stopped, no user session left on the databases |
| `Backup` | Final backups WITH CHECKSUM, verified, sent to the private storage (one folder per database) |
| `Restore` | Runs Azure DMS offline (`Microsoft.DataMigration/databaseMigrations`, `2025-06-30`) in `ContosoDMSDemo` with `authType: ManagedIdentity` so SQL Managed Instance restores both databases directly from the private keyless storage account (no SAS, no storage key, no SHIR) |
| `Cutover` | Gives the website identity access to SQL MI, points the website to it, and puts it online once the modernized code is deployed |
| `Evidence` | Builds the evidence register from the files of `Prepare` and of the last rehearsal: `artifacts/03-evidence/index.md` to read, `evidence.json` and `prerequisite-request.json` in the format of the `generate-migration-prerequisite-plan` skill, and `register.json` for the cockpit. Reads files only. `Prepare` runs it at the end |
| `Validation` | Copies the report of the `validate-post-migration-data` skill from the customer server into `artifacts/06-validation.md`. Without a report newer than the restore, runs the same `RowCount` profile as a script and labels it as a rehearsal result |
| `Reset` | Puts the demo back in its starting state: databases deleted from SQL MI, customer server online again, "coming soon" page on the new website, run evidence moved to `artifacts/runs/` |
| `Teardown` | Deletes the resource group, after asking to type its name. Keeps the local passwords |

## Passwords

- **Where**: generated once, encrypted for the current Windows user (DPAPI) in `.state/secrets.json`, never committed.
- **Use**: `./scripts/secret.ps1` lists them, `./scripts/secret.ps1 <name>` copies one to the clipboard without showing it.

## What "re-runnable" means

- **Every phase** checks the state before acting, acts only when needed, and prints `OK` (already in place), `SKIP` (not applicable) or `DONE` (just done).
- **Passwords** are generated once, then reused.
- **SQL MI** is never re-created if it already exists, and its network rules, managed by the service, are never redeployed.
- **The website** is copied to the server only when its code changed (file fingerprint).
- **The appliance** is registered only once: a registered appliance that has discovered the server is left as it is.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `AllocationFailed` when creating a VM | No capacity left for this size in the region | Change the size in `config/settings.json` (an equivalent of the same shape), then run `Infra` again |
| `RequestDisallowedByPolicy` on SQL MI | The tenant requires Microsoft Entra-only authentication at creation | Already handled in `infra/modules/sqlmi.bicep` |
| `ConflictWithNetworkIntentPolicy` on the network | SQL MI owns its subnet and manages the rules of its NSG and route table | Already handled: `Infra` detects it and no longer redeploys them |
| A Run Command returns an old result | Azure does not run an unchanged managed Run Command again | Already handled: each call gets a unique marker |
| Bastion: "The target machine is unreachable 168.63.129.16" | The tenant governance deleted the RDP rule that Bastion Developer needs: it removes RDP opened to a public address, and 168.63.129.16 is one | `demo.ps1 -Phase Start` puts it back. The cockpit check "Bastion access to the VMs" turns red when it is missing |
| Bastion to the appliance fails even with the rule | Since its registration, the appliance closes RDP in its own firewall | Not needed: the scripts drive the appliance. To see its page, open `https://10.10.2.10:44368` from a Bastion session on CONTOSO-SQL14, as `CONTOSO-APPL\contosoadmin` |
| The appliance VM shows "VM agent not ready", or stays "Updating" | The appliance installer turns off the Azure agent, by design | Expected ([ADR 0007](adr/0007-appliance-without-azure-agent.md)). Manage this VM through Bastion |
| Azure sign-in requested again | The token in the isolated profile expired | Open the link shown and enter the device code |
| Modernize CLI: "Could not determine the installed GitHub Copilot CLI version" | Started from a Copilot CLI session, it uses that session's Copilot CLI | Use `scripts/modernize.ps1` |
| Modernize CLI: "Failed to install .NET AppCAT tool" | nuget.org blocked on the corporate network | Use `scripts/modernize.ps1` |
| `... was unexpected at this time` from `az` | On Windows, `az` is a batch file and `cmd.exe` parses `( ) & \|` in the arguments | Already handled: `Invoke-Az` starts the Azure CLI through its own Python |
| DMS portal wizard cannot list containers on `fgicatstpl7gxq` | The storage account has `publicNetworkAccess: Disabled` and `allowSharedKeyAccess: false`, so a browser outside the VNet cannot list folders | Already handled: `Restore` starts Azure DMS offline through ARM (`2025-06-30`) with `authType: ManagedIdentity`, so SQL MI reads directly over its private endpoint |
| Website error 500 on `/` after cutover (`InvalidOperationException` on `AntiForgeryToken`) | App Service Entra Easy Auth does not emit the legacy ACS `identityprovider` claim | Fixed in `contoso-orders` (`modernize/to-azure`, `Global.cs`): `AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier` |
| Website error 500 after the cutover, `FileLoadException` on `Azure.Core` in the App Service event log | Missing binding redirect in `Web.config` (.NET Framework) | Fixed in `contoso-orders` ([PR #2](https://github.com/fredgis/contoso-orders/pull/2)). To read the event log: Kudu, `LogFiles/eventlog.xml` |
