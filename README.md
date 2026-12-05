<p align="center">
  <img src="docs/media/banner.jpg" alt="Azure SQL and application migration experience with Azure Catalyst, Modernize CLI and SQL migration skills" width="100%">
</p>

<h1 align="center">Azure SQL &amp; App Migration Experience</h1>

<p align="center">
  <strong>How Azure Catalyst, GitHub Copilot Modernize CLI, and the Microsoft SQL migration skills work together across discovery, code modernization, target decision, prerequisite gating, database migration, and post-migration validation, illustrated live with a SQL Server 2014 + ASP.NET sample workload.</strong>
</p>

<p align="center">
  <a href="https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview?view=migrate"><img src="https://img.shields.io/badge/Azure-Catalyst%20(Azure%20Migrate)-0f6cbd?style=flat-square&logo=microsoftazure&logoColor=white" alt="Azure Catalyst"></a>
  <a href="https://learn.microsoft.com/en-us/azure/developer/github-copilot-app-modernization/overview"><img src="https://img.shields.io/badge/GitHub%20Copilot-Modernize%20CLI-24292f?style=flat-square&logo=githubcopilot&logoColor=white" alt="Modernize CLI"></a>
  <a href="https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration"><img src="https://img.shields.io/badge/Copilot%20CLI-SQL%20Migration%20Skills-037579?style=flat-square" alt="SQL Migration Skills"></a>
  <img src="https://img.shields.io/badge/Network-Private%20VNets%20%26%20Entra%20Only-5c2d91?style=flat-square" alt="Private VNets and Entra Only">
  <img src="https://img.shields.io/badge/Automation-Idempotent%20IaC%20%26%20Replayable-107c10?style=flat-square" alt="Idempotent IaC and Replayable">
</p>

<p align="center">
  <a href="#tools-and-roles"><b>Tools &amp; roles</b></a> &nbsp;·&nbsp;
  <a href="#the-6-step-migration-workflow"><b>6-step workflow</b></a> &nbsp;·&nbsp;
  <a href="#sample-workload-contoso-orders"><b>Sample workload &amp; live run</b></a> &nbsp;·&nbsp;
  <a href="#architecture"><b>Architecture</b></a> &nbsp;·&nbsp;
  <a href="#local-cockpit-and-sample-deliverables"><b>Cockpit &amp; deliverables</b></a> &nbsp;·&nbsp;
  <a href="#deploy-in-your-own-azure-environment"><b>Deploy</b></a> &nbsp;·&nbsp;
  <a href="#play-it-again-reset-and-teardown"><b>Reset</b></a>
</p>

---

## Tools and roles

Modernizing a SQL Server workload and its application rarely fits inside a single tool. Three Microsoft layers divide the work, and the same pattern applies to any SQL Server and web application estate: **Azure Catalyst** sees and moves what runs in production; **Modernize CLI** updates application code when source is available; **SQL skills** pick the target, verify prerequisites, and check migrated data.

| Layer &amp; official link | Scope &amp; steps | When to use it | What it does |
|---|---|---|---|
| **[Azure Catalyst](https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview?view=migrate)**<br/><sub>`learn.microsoft.com/en-us/azure/migrate`</sub> | Portfolio &amp; production<br/>Steps 1 &amp; 5 | Always there, even without source code | Inventories running servers, SQL Server, databases, IIS, dependencies, performance and cost. Runs the Azure SQL assessment, builds migration waves, and restores databases via Azure DMS offline. |
| **[GitHub Copilot Modernize CLI](https://learn.microsoft.com/en-us/azure/developer/github-copilot-app-modernization/overview)**<br/><sub>`learn.microsoft.com/.../github-copilot-app-modernization`</sub> | Application code<br/>Steps 2 &amp; 4 | Whenever source code is available (Git or local folder) | Reads and transforms .NET, Java and JS/TS code for Azure. Replaces `System.Data.SqlClient` and plaintext passwords with Entra Managed Identity, patches NuGet CVEs, and prepares a pull request. Cannot see inside SQL Server. |
| **[Microsoft SQL Migration Skills](https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration)**<br/><sub>`github.com/microsoft/microsoft-sql`</sub> | Decision &amp; governance<br/>Steps 3, 5 Go &amp; 6 | Fills the decision and verification gap | Picks target and migration method from Catalyst, code insights and customer answers (`recommend-migration-path`), checks sha256 prerequisite evidence before Go (`generate-migration-prerequisite-plan`), and verifies tables and row counts after cutover (`validate-post-migration-data`). |

### For the web application alone: with or without source code?

| Situation | Tool | What it inspects and changes |
|---|---|---|
| **No source code** *(or no code change wanted)* | **[Azure Catalyst](https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview?view=migrate)** alone | Inspects the production runtime (IIS or Tomcat, AppPool, bindings, performance, App Service sizing) and can move binaries as-is to App Service on VMware. |
| **Git or local source** | **[Modernize CLI](https://learn.microsoft.com/en-us/azure/developer/github-copilot-app-modernization/overview)** | Inspects inside the code (`Web.config`, packages, OS calls, SQL authentication) and rewrites the application for Azure (managed identity, Key Vault, .NET upgrade, containerization). |
| **Both together** *([Add code insights](https://learn.microsoft.com/en-us/azure/migrate/add-copilot-code-insights?view=migrate))* | **Catalyst + Modernize CLI** | Catalyst folds Modernize CLI code findings into its IIS runtime view to refine App Service readiness and estimate remediation effort. |

---

## The 6-step migration workflow

![The 6-step migration workflow: discover, read the code, decide, adapt the code, migrate, check](docs/media/architecture-flow.svg)

| Step | Tool | Role in the workflow | Illustrated on Contoso Orders |
|---|---|---|---|
| **1. Discover** | Azure Catalyst | Inventories servers, SQL instances, databases and web apps, then runs Azure SQL readiness assessments and wave planning. | `ContosoOrders` and `ContosoArchive` rated Suitable for SQL MI; SQL Database flagged ConditionallySuitable (`CrossDatabaseReferences`, `ServiceBroker`). |
| **2. Read the code** | Modernize CLI | Scans the source repository (`modernize assess`) for cloud-readiness blockers, legacy drivers, secrets and OS dependencies. | Finds `System.Data.SqlClient` (31 occurrences) and a plaintext SQL login in `Web.config`, while missing the cross-database view inside SQL Server. |
| **3. Decide** | SQL skills | `recommend-migration-path` combines Steps 1 and 2 with customer answers; `generate-migration-prerequisite-plan` outputs the baseline checklist. | Selects Azure SQL Managed Instance via Azure DMS (offline) (`controlPlane: azure-migrate`) with full rule trace and baseline prerequisites (`1/21` settled). |
| **4. Adapt the code** | Modernize CLI | Generates and runs the remediation plan steered by Step 3's target, fixes CVEs, opens a pull request, and deploys to App Service behind a waiting page. | Switches to `Microsoft.Data.SqlClient 6.0.2` + Managed Identity, clears 2 CVEs (`Pkcs` `8.0.1 -> 8.0.2`), opens [PR #3](https://github.com/fredgis/contoso-orders/pull/3) while keeping `main` on `legacy-2014`. |
| **5. Migrate** | SQL skills + Azure Catalyst / DMS | Re-runs `generate-migration-prerequisite-plan` with sha256 evidence for the human Go decision; freezes the source, backs up with checksums to private keyless storage, restores via Azure DMS offline, and switches over. | Go plan jumps to `11/21` settled; cutover completes in **8 min 47 s** of downtime with zero passwords, SAS tokens or storage keys. |
| **6. Check** | SQL skills | Runs `validate-post-migration-data` (`RowCount`, quiesced) over the private network to compare source and target tables and row counts. | `5/5` tables and `23,814 / 23,814` rows matched (`0` difference), **12 min 45 s** from freeze to validated. |

Each step reads only what previous steps produced (`scripts/build-input.ps1`, verified by sha256 in `artifacts/chain.json`). The only hand-written input is `config/customer-answers.json`. Every Live CLI step records its last successful run in `.state/cli-runs/` for 30-second replays.

---

## Sample workload: Contoso Orders

To demonstrate the workflow against real Azure resources rather than mock data, the repository provisions a self-contained sample workload: **Contoso Orders**, a 2014-era ASP.NET MVC 5 portal and two SQL Server 2014 SP3 Express databases (`ContosoOrders` and `ContosoArchive`) running on one private VM (`CONTOSO-SQL14`), moving to passwordless Azure SQL Managed Instance and Azure App Service.

### Live cutover run (under 15 minutes)

Measured live on **5 December 2026** from planned freeze on `CONTOSO-SQL14` to verified row counts on `fgicat-sqlmi-pl7gxq`:

<p align="center">
  <img src="docs/media/migration-timeline.svg" alt="Live migration timeline: 8 min 47 s downtime, 12 min 45 s freeze to validated" width="740">
</p>

| Phase | Elapsed | Measured result |
|---|---:|---|
| **Freeze** | `0 min 00 s` | Maintenance page on `CONTOSO-SQL14`, order generator disabled, `0` open SQL sessions (RPO 0) |
| **Backup** | `+2 min 34 s` | Full backups `WITH CHECKSUM` + `RESTORE VERIFYONLY` uploaded to private keyless Blob storage via Entra ID |
| **Restore (Azure DMS offline)** | `+5 min 34 s` | `ContosoOrders` and `ContosoArchive` `Online` on SQL Managed Instance (`authType: ManagedIdentity`, no SAS, no storage keys, no SHIR) |
| **Switch-over** | `+8 min 47 s` | App Service live on Azure SQL Managed Instance (`12.0.2000.8`) with System-Assigned Managed Identity |
| **Post-migration check** | `+12 min 45 s` | `5/5` tables and `23,814 / 23,814` rows matched (`0` difference across `Customers`, `Products`, `Orders`, `OrderLines`, `ArchivedOrders`) |

---

## Architecture

### Before: one private server at Contoso

![Before: one server with IIS and SQL Server 2014](docs/media/architecture-before.svg)

SQL Server 2014 Express left extended support in July 2024 with no further security patches. The website database password sits in plaintext inside `Web.config`, and one VM hosts both IIS and SQL Server with a cross-database view (`dbo.vCustomerHistory`) joining `ContosoOrders` and `ContosoArchive` by three-part name.

### During the migration: private peered network

Both networks stay private (no public SQL endpoints, keyless storage with `allowSharedKeyAccess: false` and `publicNetworkAccess: Disabled`), connected by VNet peering acting as the customer VPN.

![During the migration: the appliance, Catalyst, the backups and the code, step by step](docs/media/architecture-during.svg)

### After: passwordless PaaS on Azure

![After: App Service and SQL Managed Instance on a private network](docs/media/architecture-after.svg)

Azure SQL Managed Instance (General Purpose, Sweden Central) runs private-only and Entra-only, patched and backed up by Azure. Azure App Service sits behind Microsoft Entra Easy Auth and authenticates to SQL MI with its System-Assigned Managed Identity (no passwords, SAS tokens, or storage keys), while `dbo.vCustomerHistory` works unchanged across both databases.

---

## Local cockpit and sample deliverables

The local Fluent 2 cockpit tracks the 6 steps, live Azure state, architecture diagrams, prerequisite tiles, migration run timeline, a **Live CLI** panel (Copilot CLI SQL skills and Modernize CLI, live or 30 s replay), a 6-step **Results** viewer, **Tools & roles**, **Buttons & actions**, and an inline **Migration report** tab hosting both deliverables below.

![The cockpit: all 6 steps green with live architecture and Live CLI](docs/media/cockpit.png)

### Sample project deliverables (Markdown + PDF)

Two sample deliverables sit in `docs/report/` and open inline inside the cockpit's **Migration report** tab with one-click PDF and Markdown downloads:

| Deliverable | Audience | Read online | Download PDF |
|---|---|---|---|
| **Migration report** *(5 December live run)* | Technical & business summary of the completed cutover: all 6 steps, architecture diagrams, `Web.config` / `Global.cs` diffs, `8 min 47 s` cutover and `23,814 / 23,814` validation | [docs/report/migration-report.md](docs/report/migration-report.md) | [migration-report.pdf](docs/report/migration-report.pdf) *(14 pages, A4)* |
| **Global project migration plan** *(partner handover)* | Microsoft Solutions Partner delivery blueprint (`CONTOSO-AZMIG-2026`): governance & RACI, `recommend-migration-path` output, 4-week WBS & Gantt schedule, 21-item prerequisite gate, Catalyst / Modernize CLI / DMS runbooks, RAID risks and rollback | [docs/report/migration-plan.md](docs/report/migration-plan.md) | [migration-plan.pdf](docs/report/migration-plan.pdf) *(12 pages, A4)* |

---

## Deploy in your own Azure environment

Every setup step is idempotent and scripted so you can recreate the demo in any Azure subscription.

### Prerequisites on your PC

| Tool | Purpose |
|---|---|
| PowerShell 7.2+ (`pwsh`) | Runs `scripts/demo.ps1` and helper scripts |
| Azure CLI (`az`) | Deploys Bicep templates, drives Run Commands, queries Catalyst and DMS |
| Node.js 22+ (`node`) | Runs the local cockpit server (`cockpit/server.js`) |
| Git and GitHub CLI (`gh`, signed in) | Hosts the sample customer repo (`contoso-orders`) and pull requests |
| GitHub Copilot CLI (`copilot`) + [`microsoft-sql-migration`](https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration) | Runs the 3 SQL migration skills in Steps 3, 5 and 6 |
| Modernize CLI (`winget install GitHub.Copilot.modernization.agent`) + VS Build Tools (.NET 4.7.2 + MSBuild) | Scans, modernizes and compiles `contoso-orders` in Steps 2 and 4 |

### Deploy step by step

1. Clone the repository and configure your subscription and GitHub owner:

```powershell
git clone https://github.com/fredgis/AzureCatalystDemo.git
cd AzureCatalystDemo

# Create your local .env (never committed) with your subscription ID and Entra tenant ID
Copy-Item .env.example .env
notepad .env

# Edit config/settings.json for your own resourceGroup, namePrefix, location, and appRepo.owner
notepad config/settings.json
```

2. Sign in to your target Azure tenant using an isolated profile (device code, leaving your default Azure CLI profile untouched):

```powershell
$env:AZURE_CONFIG_DIR = "$env:USERPROFILE\.azure-contoso"
az login --use-device-code --tenant "<YOUR_TENANT_ID>"
az account set --subscription "<YOUR_SUBSCRIPTION_ID>"
```

3. Provision the environment (every phase checks state first and can be re-run safely):

```powershell
./scripts/demo.ps1 -Phase Bootstrap   # Resource group and Azure resource providers
./scripts/demo.ps1 -Phase Infra       # Private VNets, peering, VMs, Bastion, SQL MI (free offer, ~2 h first time), App Service, private keyless storage
./scripts/demo.ps1 -Phase Source      # Installs SQL Server 2014 SP3 Express, IIS, ContosoOrders + ContosoArchive DBs, discovery accounts
./scripts/demo.ps1 -Phase App         # Deploys the 2014 site to IIS and creates your private contoso-orders repo tagged legacy-2014
./scripts/demo.ps1 -Phase Catalyst    # Creates Azure Catalyst project, server/master sites, assessment project and appliance key
./scripts/demo.ps1 -Phase Appliance   # Installs and registers the Catalyst appliance (one device-code sign-in) and starts discovery
./scripts/demo.ps1 -Phase Prepare     # Configures Entra roles, website MI login, private connectivity and backup-read evidence
./scripts/demo.ps1 -Phase Status -Deep
```

4. Create the Azure SQL assessment in the portal (once guest discovery finishes, about 30 min):

Open Azure Portal -> `contoso-catalyst` -> **Assess** -> **Create assessment** (`contoso-orders-sql`, Sweden Central, `As on-premises`, select `CONTOSO-SQL14`, `MSSQLSERVER` and the IIS sites). Once it reaches `Completed`, start the local cockpit and run Steps 2 through 6.

*(To regenerate the PDF deliverables: `python cockpit/tools/build-report-pdf.py` and `python cockpit/tools/build-plan-pdf.py`.)*

---

## Launch the local cockpit

Start the cockpit on `127.0.0.1` (no external exposure, no npm dependencies):

```powershell
$env:AZURE_CONFIG_DIR = "$env:USERPROFILE\.azure-contoso"
node cockpit/server.js
```

Open in your browser:
- Rehearsal and stage view: `http://localhost:8080`
- Presentation mode (hides rehearsal tools): `http://localhost:8080/?mode=present`

---

## Play it again (reset and teardown)

One command rewinds the demo to Step 2 in about 2 minutes without redeploying Azure resources:

```powershell
./scripts/demo.ps1 -Phase Reset
```

| Reset puts back | Reset keeps |
|---|---|
| `CONTOSO-SQL14` online with IIS and background order traffic | Azure infrastructure, Catalyst discovery, assessment and wave |
| `fgicat-sqlmi-pl7gxq` empty (migrated DBs and DMS tracking deleted) | App Service modernized deployment, Managed Identity and SQL MI login |
| Under-construction waiting page back on App Service; cockpit rewound to Step 2 with **Ready to migrate?** and **Migration run** cleared | Committed artifacts, `.state/cli-runs/` replays (ready to advance each step via live run or replay), and `artifacts/runs/<date>/` archive |

Stop hourly-billed compute between rehearsals (VMs and SQL MI), then start it back when needed:

```powershell
./scripts/demo.ps1 -Phase Stop
./scripts/demo.ps1 -Phase Start
```

Delete the demo resource group and Entra app registration:

```powershell
./scripts/demo.ps1 -Phase Teardown
```

---

## Cockpit buttons

<sub>Under **Rehearsal tools** at the bottom of the cockpit (also listed in the **Buttons & actions** tab). Each button runs one idempotent phase of <code>scripts/demo.ps1</code>. All three SQL skills and Modernize CLI run from the **Live CLI** panel.</sub>

| <sub>Demo environment</sub> | <sub>What it does</sub> |
|---|---|
| <sub>**Check**</sub> | <sub>Deep check across Azure and inside the VMs (SQL 2014, old IIS website, appliance port 44368, about 1 min).</sub> |
| <sub>**Refresh**</sub> | <sub>Refreshes Azure and artifact state without running inside the VMs (also runs automatically every 60 s).</sub> |
| <sub>**Start**</sub> | <sub>Starts both VMs and SQL MI, and restores the Bastion RDP rule if tenant governance removed it.</sub> |
| <sub>**Stop**</sub> | <sub>Deallocates VMs and stops SQL MI to save cost; nothing is deleted.</sub> |
| <sub>**Reset**</sub> | <sub>Rewinds to Step 2: SQL MI empty, old IIS site live, waiting page back on App Service, Prerequisites & Migration run cleared.</sub> |

| <sub>Wave steps by script (in order)</sub> | <sub>What it does</sub> |
|---|---|
| <sub>**Prepare**</sub> | <sub>Configures and verifies technical prerequisites (Entra Directory Readers, website MI login, private DNS/1433 tests, backup read test, DMS provider).</sub> |
| <sub>**Evidence**</sub> | <sub>Compiles verified sha256 evidence from Steps 1 to 4 into <code>artifacts/03-evidence/prerequisite-request.json</code> for the Go decision skill.</sub> |
| <sub>**Freeze**</sub> | <sub>Starts the planned offline window (RPO 0): IIS maintenance page on, activity generator stopped, 0 open SQL sessions.</sub> |
| <sub>**Backup**</sub> | <sub>Takes checksummed, verified full backups of both databases and uploads one <code>.bak</code> per folder to private keyless Blob storage via Entra ID.</sub> |
| <sub>**Restore (DMS offline)**</sub> | <sub>Runs Azure DMS offline (<code>Microsoft.DataMigration/databaseMigrations</code>, <code>authType: ManagedIdentity</code>) so SQL MI restores directly over its private endpoint.</sub> |
| <sub>**Switch over**</sub> | <sub>Verifies App Service Managed Identity access on SQL MI, removes the waiting page and opens the new website live.</sub> |

---

## Documentation and ADRs

| Topic | Document |
|---|---|
| Complete documentation index | [docs/README.md](docs/README.md) |
| Sample project report | [docs/report/migration-report.md](docs/report/migration-report.md) · [PDF](docs/report/migration-report.pdf) |
| Global project migration plan (partner handover) | [docs/report/migration-plan.md](docs/report/migration-plan.md) · [PDF](docs/report/migration-plan.pdf) |
| Scene-by-scene demo script | [docs/02-demo-flow.md](docs/02-demo-flow.md) |
| Where each SQL skill runs | [docs/03-sql-skills.md](docs/03-sql-skills.md) |
| Infrastructure, sizing and costs | [docs/01-architecture.md](docs/01-architecture.md) |
| Local cockpit guide | [docs/04-cockpit.md](docs/04-cockpit.md) |
| Operations, preparation and runbook | [05-operations.md](docs/05-operations.md) · [06-preparation.md](docs/06-preparation.md) · [08-cutover-runbook.md](docs/08-cutover-runbook.md) |
| Architecture decision records | [docs/adr/](docs/adr/) (`0001` to `0009`) |