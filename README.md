<p align="center">
  <img src="docs/media/banner.jpg" alt="Contoso SQL 2014 to Azure: an old server and its website move to Azure, live, in 35 minutes" width="100%">
</p>

<h1 align="center">Contoso SQL 2014 to Azure: End-to-End Migration Demo</h1>

<p align="center">
  <img src="https://img.shields.io/badge/Azure-Catalyst%20(Azure%20Migrate)-0f6cbd?style=flat-square&logo=microsoftazure&logoColor=white" alt="Azure Catalyst">
  <img src="https://img.shields.io/badge/GitHub%20Copilot-Modernize%20CLI-24292f?style=flat-square&logo=githubcopilot&logoColor=white" alt="Modernize CLI">
  <img src="https://img.shields.io/badge/Copilot%20CLI-SQL%20Migration%20Skills-037579?style=flat-square" alt="SQL Migration Skills">
  <img src="https://img.shields.io/badge/Target-SQL%20MI%20%2B%20App%20Service-107c10?style=flat-square" alt="SQL MI and App Service">
  <img src="https://img.shields.io/badge/Network-Private%20Endpoints%20%26%20Entra%20Only-5c2d91?style=flat-square" alt="Private Endpoints and Entra Only">
</p>

<p align="center">
  <a href="#the-demo-in-6-steps"><b>6 Steps</b></a> &nbsp;·&nbsp;
  <a href="#architecture"><b>Architecture</b></a> &nbsp;·&nbsp;
  <a href="#live-cockpit--sample-report"><b>Cockpit &amp; Report</b></a> &nbsp;·&nbsp;
  <a href="#deploy-in-your-own-azure-environment"><b>Deploy From Scratch</b></a> &nbsp;·&nbsp;
  <a href="#launch-the-local-cockpit"><b>Local Cockpit</b></a> &nbsp;·&nbsp;
  <a href="#play-it-again-reset--teardown"><b>Reset</b></a> &nbsp;·&nbsp;
  <a href="docs/README.md"><b>Docs</b></a>
</p>

---

Move an end-of-support **SQL Server 2014 Express** server and its **ASP.NET MVC 5** website (**Contoso Orders**) to passwordless **Azure SQL Managed Instance** and **Azure App Service**, live in 35 minutes, completely private and idempotent.

Three Microsoft tools share the work across three complementary layers, with zero overlap and zero hand-written glue between steps:

| Layer | Tool | What it does | What it does not do |
|---|---|---|---|
| **Portfolio & Production** | **Azure Catalyst** *(Azure Migrate)* | Discovers servers, SQL Server, databases and IIS without source code; assesses Azure SQL readiness; orchestrates migration waves and runs **Azure DMS offline** | Does not pick the migration method, build prerequisite evidence registers, or edit application code |
| **Application Code** | **Modernize CLI** *(GitHub Copilot modernization)* | Scans `.NET Framework 4.7.2` source (`legacy-2014`), replaces `System.Data.SqlClient` and plaintext SQL logins with **Entra Managed Identity**, patches CVEs, and opens a pull request | Does not see infrastructure or SQL Server internals (defaults to Azure SQL Database when run alone) |
| **Decision & Governance** | **SQL Migration Skills** *([`microsoft-sql-migration`](https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration))* | Reconciles Catalyst findings, code analysis and business constraints to select target and method, checks sha256 prerequisite evidence before Go, and validates tables and row counts after cutover | Does not scan servers or execute cloud changes |

> **For web applications specifically:** without source code, **Catalyst alone** inspects runtime IIS/Tomcat telemetry and sizes App Service. With source code (Git or local folder), **Modernize CLI** inspects and rewrites the code. Used together (*Add code insights*), Catalyst combines both views.

---

## The Demo in 6 Steps

![The demo in 6 steps: discover, read the code, decide, adapt the code, migrate, check](docs/media/architecture-flow.svg)

| Step | Tool | What happens | What the audience sees |
|---|---|---|---|
| **1. Discover** | Azure Catalyst | The appliance inventories `CONTOSO-SQL14` (OS, SQL Server 2014, 2 databases, IIS, software) and Catalyst runs the Azure SQL assessment (`contoso-orders-sql-sql`) and wave plan. | `ContosoOrders` and `ContosoArchive` rated **Suitable** for SQL MI; SQL Database flagged **ConditionallySuitable** (`CrossDatabaseReferences`, `ServiceBroker`). |
| **2. Read the code** | Modernize CLI | Scans `contoso-orders` at tag `legacy-2014` in an isolated git worktree (`modernize assess`). | `System.Data.SqlClient` (31 occurrences) and plaintext SQL credentials in `Web.config`, plus why code analysis alone misses the cross-database view. |
| **3. Decide** | SQL skills | `recommend-migration-path` combines Steps 1 and 2 with customer answers (`config/customer-answers.json`); `generate-migration-prerequisite-plan` outputs the initial checklist. | **Azure SQL Managed Instance** via **Azure DMS (offline)** (`controlPlane: azure-migrate`), full Phase A trace, and baseline `blocked` checklist. |
| **4. Adapt the code** | Modernize CLI | Plans and executes the code migration toward SQL MI Managed Identity, patches CVEs (`System.Security.Cryptography.Pkcs`), opens **PR #3** (kept open; `main` stays on `legacy-2014`), and deploys to App Service behind a "coming soon" page. | Reviewable pull request with zero passwords left in code and zero CVEs. |
| **5. Migrate** | SQL skills + Azure Catalyst / DMS | Re-runs `generate-migration-prerequisite-plan` with sha256 evidence (Go decision); freezes IIS (RPO 0), takes checksummed backups to private keyless Blob storage, restores both databases via **Azure DMS offline** (`ManagedIdentity`, ~2 min), and switches the website live. | Live cutover timeline; the new App Service site opens passwordlessly and displays **Azure SQL Managed Instance**. |
| **6. Check** | SQL skills | Runs `validate-post-migration-data` (`RowCount`, quiesced) from the private network via Live CLI. | Exact table inventory and source-vs-target row counts with cutoff LSN proof. |

Every step reads only what previous steps produced (`scripts/build-input.ps1`, verified by sha256 in `artifacts/chain.json`). The only hand-written input is `config/customer-answers.json`.

---

## Architecture

### Before: One Private Server at Contoso

![Before: one server with IIS and SQL Server 2014](docs/media/architecture-before.svg)

1. **SQL Server 2014 Express** has been out of extended support since July 2024 (no security patches).
2. The website password sits in plaintext inside `Web.config`.
3. Single server hosting both IIS and SQL Server, with a cross-database view (`dbo.vCustomerHistory`) joining `ContosoOrders` and `ContosoArchive` via a three-part name.

### During the Migration: Private Peered Network

Both networks are completely private (no public SQL endpoints, keyless storage `allowSharedKeyAccess: false`, `publicNetworkAccess: Disabled`), connected by VNet peering simulating an enterprise VPN / ExpressRoute.

![During the migration: the appliance, Catalyst, the backups and the code, step by step](docs/media/architecture-during.svg)

### After: Passwordless Managed PaaS on Azure

![After: App Service and SQL Managed Instance on a private network](docs/media/architecture-after.svg)

1. **Azure SQL Managed Instance** (General Purpose, Sweden Central): fully patched, backed up, private endpoint only, Microsoft Entra authentication only.
2. **Azure App Service** with **Microsoft Entra Easy Auth** and **System-Assigned Managed Identity**: zero passwords, zero SAS tokens, zero storage keys anywhere.
3. The cross-database view `dbo.vCustomerHistory` continues to work unchanged across both databases.

---

## Live Cockpit & Sample Report

The local Fluent 2 cockpit tracks every step, live Azure state, architecture diagrams, prerequisite tiles, migration run timeline, an interactive **Live CLI** drawer (Copilot CLI SQL skills + Modernize CLI), a 6-step **Results** viewer, **Tools & roles**, **Buttons & actions**, and an inline **Migration report** tab.

![The cockpit: all 6 steps green with live architecture and Live CLI](docs/media/cockpit.png)

### Executive Sample Project Report

A complete project report generated from the 4 December 2026 live execution (all 6 phases, embedded vector architecture diagrams, prerequisite matrix, DMS offline restore, and validation results) is included in the repository and readable directly in the cockpit's **Migration report** tab:

- **Read online (Markdown):** [docs/report/migration-report.md](docs/report/migration-report.md)
- **Download executive PDF (7 pages, A4):** [docs/report/migration-report.pdf](docs/report/migration-report.pdf)

---

## Deploy in Your Own Azure Environment

Everything in this repository is idempotent and scripted so you can recreate the entire environment in your own Azure subscription.

### Prerequisites on Your PC

| Tool | Purpose |
|---|---|
| **PowerShell 7.2+** (`pwsh`) | Runs `scripts/demo.ps1` and helper scripts |
| **Azure CLI** (`az`) | Deploys Bicep templates, drives Run Commands, queries Catalyst and DMS |
| **Node.js 22+** (`node`) | Runs the local cockpit server (`cockpit/server.js`) |
| **Git & GitHub CLI** (`gh`, signed in) | Hosts the sample customer repo (`contoso-orders`) and pull requests |
| **GitHub Copilot CLI** (`copilot`) + [`microsoft-sql-migration`](https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration) plugin | Runs the 3 SQL migration skills in Steps 3, 5, and 6 |
| **Modernize CLI** (`winget install GitHub.Copilot.modernization.agent`) + **Visual Studio Build Tools** (.NET Framework 4.7.2 + MSBuild) | Scans, modernizes, and compiles `contoso-orders` in Steps 2 and 4 |

### Step-by-Step Deployment

**1. Clone the repository and configure your target subscription and GitHub owner:**

```powershell
git clone https://github.com/fredgis/AzureCatalystDemo.git
cd AzureCatalystDemo

# 1. Create your local .env (never committed) with your subscription ID and Entra tenant ID
Copy-Item .env.example .env
notepad .env

# 2. Edit config/settings.json to match your own resourceGroup, namePrefix, region, and appRepo.owner
notepad config/settings.json
```

**2. Sign in to your target Azure tenant using an isolated profile (device code, keeps your default Azure CLI profile untouched):**

```powershell
$env:AZURE_CONFIG_DIR = "$env:USERPROFILE\.azure-contoso"
az login --use-device-code --tenant "<YOUR_TENANT_ID>"
az account set --subscription "<YOUR_SUBSCRIPTION_ID>"
```

**3. Provision the full environment (each phase is idempotent and safe to re-run):**

```powershell
# All infrastructure, source server, legacy app, Catalyst project, appliance and prerequisites
./scripts/demo.ps1 -Phase Bootstrap   # Resource group and Azure resource providers
./scripts/demo.ps1 -Phase Infra       # Private VNets, peering, VMs, Bastion, SQL MI (free offer, ~2 h first time), App Service, private keyless storage
./scripts/demo.ps1 -Phase Source      # Installs SQL Server 2014 SP3 Express, IIS, ContosoOrders + ContosoArchive DBs, discovery accounts
./scripts/demo.ps1 -Phase App         # Deploys the 2014 site to IIS and creates your private contoso-orders repo tagged legacy-2014
./scripts/demo.ps1 -Phase Catalyst    # Creates Azure Catalyst project, server/master sites, assessment project and appliance key
./scripts/demo.ps1 -Phase Appliance   # Installs and registers the Catalyst appliance (one device-code sign-in) and starts discovery
./scripts/demo.ps1 -Phase Prepare     # Configures Entra roles, website MI login, private connectivity & backup-read evidence
./scripts/demo.ps1 -Phase Status -Deep
```

**4. Complete the one portal step (after Catalyst finishes guest discovery, ~30 min):**
- In Azure Portal -> `contoso-catalyst` -> **Assess** -> **Create assessment** (`contoso-orders-sql`, Sweden Central, `As on-premises`, include `CONTOSO-SQL14` / `MSSQLSERVER` / IIS apps).
- Wait for `Completed`, then start the local cockpit below and play Steps 2 through 6 live.

*(Tip: regenerate the PDF report anytime after a run with `python cockpit/tools/build-report-pdf.py`.)*

---

## Launch the Local Cockpit

Run the cockpit locally on `127.0.0.1` (zero external exposure, zero npm dependencies):

```powershell
$env:AZURE_CONFIG_DIR = "$env:USERPROFILE\.azure-contoso"
node cockpit/server.js
```

Then open:
- **Rehearsal & stage view:** `http://localhost:8080`
- **Presentation mode (hides rehearsal tools):** `http://localhost:8080/?mode=present`

---

## Play It Again (Reset & Teardown)

One command rewinds the demo to its starting state in ~2 minutes without redeploying Azure resources:

```powershell
./scripts/demo.ps1 -Phase Reset
```

| Reset restores | Reset preserves |
|---|---|
| `CONTOSO-SQL14` online with IIS and background order traffic | Azure infrastructure, Catalyst discovery, assessment, and wave |
| `fgicat-sqlmi-pl7gxq` empty (migrated DBs and DMS tracking deleted) | App Service modernized deployment, Managed Identity, and SQL MI login |
| "Coming soon" page back on App Service | Code insights, recommendation, prerequisite plans, and `artifacts/runs/<date>/` archive |

To stop hourly-billed compute between rehearsals (VMs + SQL MI):

```powershell
./scripts/demo.ps1 -Phase Stop
./scripts/demo.ps1 -Phase Start
```

To delete the entire demo resource group and Entra app registration:

```powershell
./scripts/demo.ps1 -Phase Teardown
```

---

## Cockpit Buttons

<sub>Under **Rehearsal tools** at the bottom of the cockpit (also documented inside the **Buttons & actions** tab). Every button invokes one idempotent phase of <code>scripts/demo.ps1</code>. All three SQL skills and Modernize CLI run from the **Live CLI** panel.</sub>

| <sub>Demo environment</sub> | <sub>What it does</sub> |
|---|---|
| <sub>**Check**</sub> | <sub>Deep check across Azure and inside the VMs (SQL 2014, old IIS website, appliance port 44368, ~1 min).</sub> |
| <sub>**Refresh**</sub> | <sub>Refreshes Azure and artifact status without running inside the VMs (also runs automatically every 60 s).</sub> |
| <sub>**Start**</sub> | <sub>Starts both VMs and SQL MI, and restores the Bastion RDP rule if tenant governance removed it.</sub> |
| <sub>**Stop**</sub> | <sub>Deallocates VMs and stops SQL MI to save cost; nothing is deleted.</sub> |
| <sub>**Reset**</sub> | <sub>Rewinds to the starting point: SQL MI empty, old IIS site live, App Service back behind "coming soon".</sub> |

| <sub>Wave steps by script (in order)</sub> | <sub>What it does</sub> |
|---|---|
| <sub>**Prepare**</sub> | <sub>Configures and verifies technical prerequisites (Entra Directory Readers, website MI login, private DNS/1433 tests, backup read test, DMS provider).</sub> |
| <sub>**Evidence**</sub> | <sub>Compiles verified sha256 evidence from Steps 1 to 4 into <code>artifacts/03-evidence/prerequisite-request.json</code> for the Go decision skill.</sub> |
| <sub>**Freeze**</sub> | <sub>Starts the planned offline window (RPO 0): IIS maintenance page on, activity generator stopped, 0 open SQL sessions.</sub> |
| <sub>**Backup**</sub> | <sub>Takes checksummed, verified full backups of both databases and uploads one <code>.bak</code> per folder to private keyless Blob storage via Entra ID.</sub> |
| <sub>**Restore (DMS offline)**</sub> | <sub>Runs Azure DMS offline (<code>Microsoft.DataMigration/databaseMigrations</code>, <code>authType: ManagedIdentity</code>) so SQL MI restores directly over its private endpoint.</sub> |
| <sub>**Switch over**</sub> | <sub>Verifies App Service Managed Identity access on SQL MI, removes "coming soon", and opens the new website live.</sub> |

---

## Documentation & ADRs

| Topic | Document |
|---|---|
| Complete documentation index | [docs/README.md](docs/README.md) |
| Executive sample project report | [docs/report/migration-report.md](docs/report/migration-report.md) · [PDF](docs/report/migration-report.pdf) |
| Scene-by-scene demo script | [docs/02-demo-flow.md](docs/02-demo-flow.md) |
| Where each SQL skill runs | [docs/03-sql-skills.md](docs/03-sql-skills.md) |
| Infrastructure, sizing & costs | [docs/01-architecture.md](docs/01-architecture.md) |
| Local cockpit guide | [docs/04-cockpit.md](docs/04-cockpit.md) |
| Operations, preparation & runbook | [05-operations.md](docs/05-operations.md) · [06-preparation.md](docs/06-preparation.md) · [08-cutover-runbook.md](docs/08-cutover-runbook.md) |
| Architecture Decision Records | [docs/adr/](docs/adr/) (`0001` to `0009`) |