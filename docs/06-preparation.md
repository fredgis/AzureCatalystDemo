# Preparation

In short: the order of operations, from deployment to rehearsal. Manual steps are marked "manual".

| # | When | Step | How |
|---|---|---|---|
| 1 | D-2 | Resource group and providers | `demo.ps1 -Phase Bootstrap` |
| 2 | D-2 | Infrastructure. SQL MI creation can take several hours | `demo.ps1 -Phase Infra` |
| 3 | D-2 | SQL Server 2014, IIS, databases and data on the customer's server | `demo.ps1 -Phase Source` |
| 4 | D-2 | Original website deployed to IIS | `demo.ps1 -Phase App` |
| 5 | D-2 | Appliance software (20 to 40 minutes). The installer turns off the Azure agent of the VM, by design | `demo.ps1 -Phase Appliance` |
| 6 | D-2 | Azure Catalyst project, discovery sites and appliance key | `demo.ps1 -Phase Catalyst` |
| 7 | D-2 | Private access to the appliance Key Vault | `demo.ps1 -Phase Appliance` |
| 8 | D-2 | Appliance registration and discovery start. One device-code sign-in | `demo.ps1 -Phase Appliance` |
| 9 | D-1 | Catalyst assessments (SQL, website, application) | Catalyst portal |
| 10 | D-1 | Code analysis (code insights) | Modernize CLI |
| 11 | D-1 | Decision and prerequisites | SQL skills in Copilot CLI |
| 12 | D-1 | Code changes and deployment to App Service | Modernize CLI |
| 13 | D-1 | Catalyst wave and full rehearsal, then Reset | Catalyst portal, `demo.ps1 -Phase Reset` |
| 14 | D-day | Final check | Cockpit, "Rehearsal tools" drawer: "Ready for the demo" |

## Steps 6 to 8: Catalyst, by script (about 10 minutes, one sign-in)

```powershell
./scripts/demo.ps1 -Phase Catalyst
./scripts/demo.ps1 -Phase Appliance
```

- **Catalyst** creates what the portal creates, through Azure Resource Manager:
  - the project `contoso-catalyst` with its discovery, assessment and migration tools;
  - the server site and the master site (SQL Server and web apps discovery);
  - the assessment project and the appliance Key Vault;
  - the appliance entry in the discovery tool;
  - the appliance key, kept in `.state/catalyst.json` (never committed).
- **Appliance** gives the appliance a private path to its Key Vault, then registers it from the customer server, without Bastion or the portal. It calls the configuration manager of the appliance (`https://10.10.2.10:44368`) as its web page does: key, sign-in, registration, Windows and SQL credentials, the Windows credential of the guest discovery with its switch on as the page sets it on a physical appliance (Manual), server `10.10.1.10`, validation, discovery. See [ADR 0009](adr/0009-catalyst-by-script.md).
- **The only manual gesture**: the phase prints a link and a code. Sign in with the tenant administrator account (the app shown is "Microsoft Azure PowerShell", which the appliance uses). Microsoft requires this user sign-in to register an appliance.

Run again, both phases change nothing. Server discovery takes a few minutes. SQL data and the performance history need several hours, hence D-2.
## Validation skill on the customer server (manual, about 5 minutes, once)

The `Source` phase installs go-sqlcmd, the Copilot CLI and the Azure CLI on `CONTOSO-SQL14`. The sign-ins stay manual:

1. Connect to `CONTOSO-SQL14` with **Bastion** (user `contosoadmin`, password from `scripts/secret.ps1 vm-admin-password`) and open PowerShell.
2. GitHub: `copilot login --device-code`.
3. Plugin: `copilot plugin marketplace add microsoft/microsoft-sql`, then `copilot plugin install microsoft-sql-migration@microsoft-sql`.
4. Microsoft Entra, for SQL MI: `az login --use-device-code --tenant <tenant ID>`, with the SQL MI administrator account.
