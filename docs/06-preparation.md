# Preparation

In short: the order of operations, from deployment to rehearsal. Manual steps are marked "manual".

| # | When | Step | How |
|---|---|---|---|
| 1 | D-2 | Resource group and providers | `demo.ps1 -Phase Bootstrap` |
| 2 | D-2 | Infrastructure. SQL MI creation can take several hours | `demo.ps1 -Phase Infra` |
| 3 | D-2 | SQL Server 2014, IIS, databases and data on the customer's server | `demo.ps1 -Phase Source` |
| 4 | D-2 | Original website deployed to IIS | `demo.ps1 -Phase App` |
| 5 | D-2 | Appliance software (20 to 40 minutes). The installer turns off the Azure agent of the VM, by design | `demo.ps1 -Phase Appliance` |
| 6 | D-2 | Azure Catalyst project and appliance key | Manual, portal: see below |
| 7 | D-2 | Private access to the Catalyst Key Vault | `demo.ps1 -Phase Appliance` again |
| 8 | D-2 | Appliance registration and discovery start | Manual, Bastion: see below |
| 9 | D-1 | Catalyst assessments (SQL, website, application) | Catalyst portal |
| 10 | D-1 | Code analysis (code insights) | Modernize CLI |
| 11 | D-1 | Decision and prerequisites | SQL skills in Copilot CLI |
| 12 | D-1 | Code changes and deployment to App Service | Modernize CLI |
| 13 | D-1 | Catalyst wave and full rehearsal, then Reset | Catalyst portal, `demo.ps1 -Phase Reset` |
| 14 | D-day | Final check | Cockpit: "Ready for the demo" |

## Step 6: Catalyst project (script, under a minute)

```powershell
./scripts/demo.ps1 -Phase Catalyst
```

It creates the Azure Catalyst project `contoso-catalyst` in the `FGI-CATALYSTDEMO` resource group, with its discovery, assessment and migration tools, through Azure Resource Manager (the same resources as the portal). Run again, it changes nothing.

Then the appliance key: in the project, **Discover** with an appliance, for **physical servers** ("Physical or other"), appliance name `contosoappl`, **Generate key**. Keep the key for step 8.

## Step 7: private access to the Catalyst Key Vault

Key generation creates a Key Vault. The tenant policy turns off its public access, so the `Appliance` phase adds a private endpoint for it in the customer network. Run the phase again once the key exists.

## Step 8: appliance registration (manual, about 10 minutes)

1. In the portal, connect to the `CONTOSO-APPL` VM with **Bastion**. User `contosoadmin`; `scripts/secret.ps1 vm-admin-password` copies the password to the clipboard.
2. Open the appliance configuration manager (desktop shortcut, or `https://localhost:44368`).
3. Paste the project key, then sign in to Azure with the device code.
4. Add the credentials prepared by the `Source` phase:
   - Windows server: user `catalystscan`, password from `scripts/secret.ps1 catalystscan-password`. Used for the inventory, the website and the dependencies.
   - SQL Server authentication: user `catalyst_discovery`, password from `scripts/secret.ps1 sql2014-discovery-password`. Read-only, for SQL discovery.
5. Add the server to discover by its private IP address (`10.10.1.10`), then start the discovery.

Server discovery takes a few minutes. SQL data and the performance history need several hours, hence D-2.

## Validation skill on the customer server (manual, about 5 minutes, once)

The `Source` phase installs go-sqlcmd, the Copilot CLI and the Azure CLI on `CONTOSO-SQL14`. The sign-ins stay manual:

1. Connect to `CONTOSO-SQL14` with **Bastion** (user `contosoadmin`, password from `scripts/secret.ps1 vm-admin-password`) and open PowerShell.
2. GitHub: `copilot login --device-code`.
3. Plugin: `copilot plugin marketplace add microsoft/microsoft-sql`, then `copilot plugin install microsoft-sql-migration@microsoft-sql`.
4. Microsoft Entra, for SQL MI: `az login --use-device-code --tenant <tenant ID>`, with the SQL MI administrator account.
