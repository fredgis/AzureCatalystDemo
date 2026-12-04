# Contoso Orders: End-to-End SQL Server 2014 to Azure Migration Report

> **Sample Project Report** · Generated from the live end-to-end execution of **4 December 2026**
> **Source:** `CONTOSO-SQL14` (Windows Server 2019, SQL Server 2014 SP3 Express, IIS 10 / ASP.NET MVC 5)
> **Target:** Azure SQL Managed Instance (`fgicat-sqlmi-pl7gxq`, Sweden Central, Entra-only) + Azure App Service (`fgicat-orders-pl7gxq`)
> **Orchestration & Tooling:** Azure Catalyst · GitHub Copilot Modernize CLI · Microsoft SQL Migration Skills (`microsoft-sql-migration`)

---

## Executive Summary

Contoso Orders is a legacy two-database ASP.NET MVC 5 order-management application running on **SQL Server 2014 SP3 Express** (out of extended support since July 2024). This report records a complete, evidence-backed migration to **Azure SQL Managed Instance** and **Azure App Service** across all six phases of the journey.

| Key Metric | Outcome |
|---|---|
| **Databases migrated** | `ContosoOrders` (6 MB, 4 tables) and `ContosoArchive` (6 MB, 1 table), both `Online` on SQL Managed Instance |
| **Target & method chosen** | **Azure SQL Managed Instance** via **Azure DMS (offline)** (`controlPlane: azure-migrate`), aligned between Catalyst and the SQL recommendation skill |
| **Database restore time** | **2 min 13 s** via `ContosoDMSDemo` (`authType: ManagedIdentity` over private keyless Blob storage; zero SAS, zero storage keys, zero SHIR) |
| **Authentication posture** | Plaintext SQL login removed from `Web.config`; App Service authenticates passwordlessly via **Microsoft Entra Managed Identity** |
| **Security remediations** | 2 CVEs patched (`System.Security.Cryptography.Pkcs` 8.0.1 to 8.0.2); private endpoints on SQL MI and storage; Entra Easy Auth on App Service |
| **Prerequisite readiness** | Moved from **`blocked`** (Step 3) to **13 of 21 settled, 0 missing** (`unknown_requires_assessment`, Step 5 Go decision); human Go recorded by migration lead |
| **Post-migration check** | All 5 tables present (`Customers`, `Products`, `ArchivedOrders` exact match); `Orders` and `OrderLines` showed `+2` live orders written on SQL MI after cutover |

### How the Three Tools Complement Each Other

The migration relies on three distinct, non-overlapping layers rather than a single tool:

1. **Azure Catalyst (Portfolio & Production, Steps 1 & 5):** Observes running infrastructure, SQL Server instances, databases, and IIS workloads even without source code; assesses Azure SQL compatibility; orchestrates waves and runs Azure DMS offline.
2. **Modernize CLI (Application Source Code, Steps 2 & 4):** Inspects `.NET Framework 4.7.2` source code (`legacy-2014`), detects `System.Data.SqlClient` and plaintext credentials, applies code transformations, patches CVEs, and opens a reviewable pull request without seeing inside SQL Server.
3. **Microsoft SQL Migration Skills (Decision & Governance, Steps 3, 5 Go & 6):** Synthesize Catalyst findings, code analysis, and business constraints to select the target and method, build and verify the prerequisite register with sha256 hashes, and validate post-migration data integrity.

![The demo in 6 steps: discover, read the code, decide, adapt the code, migrate, check](../media/architecture-flow.svg)

---

## Architecture Overview: Before, During, and After

### Before: Legacy On-Premises Server at Contoso

One private server (`CONTOSO-SQL14`, `10.10.1.10`) hosts both IIS 10 (Contoso Orders) and SQL Server 2014 Express (`MSSQLSERVER`). A cross-database view (`dbo.vCustomerHistory`) in `ContosoOrders` reads `ContosoArchive` via a three-part name, and the website authenticates with a plaintext SQL login stored in `Web.config`.

![Before: one server with IIS and SQL Server 2014](../media/architecture-before.svg)

### During the Migration: Live Flow Across Private Networks

The Azure Catalyst appliance (`CONTOSO-APPL`, `10.10.2.10`) inventories `CONTOSO-SQL14` over WinRM and uploads metadata to `contoso-catalyst`. Modernize CLI reads `contoso-orders` at tag `legacy-2014` and opens a pull request. At cutover, final checksummed backups move over the peered private network to keyless Blob storage (`fgicatstpl7gxq`), and Azure DMS restores both databases into `fgicat-sqlmi-pl7gxq` using SQL MI's managed identity.

![During the migration: Catalyst, Modernize CLI, SQL skills, private storage and SQL MI](../media/architecture-during.svg)

### After: Passwordless Managed PaaS on Azure

The modernized website runs on Azure App Service (`fgicat-orders-pl7gxq`) protected by Microsoft Entra Easy Auth, connecting over VNet integration to Azure SQL Managed Instance (`fgicat-sqlmi-pl7gxq`) using its system-assigned managed identity. No passwords, SAS tokens, or storage keys remain in code or configuration, and the cross-database view continues to work unchanged.

![After: App Service with Entra Managed Identity connected to Azure SQL Managed Instance](../media/architecture-after.svg)

---

## Step 1: Discovery and Assessment (Azure Catalyst)

**Project:** `contoso-catalyst` (resource group `FGI-CATALYSTDEMO`, region `Sweden Central`)
**Appliance:** `CONTOSO-APPL` (Physical server stack, registered via scripted configuration manager; guest discovery switch set to Manual as required for physical appliances)

### Discovered Inventory

| Layer | Discovered Asset | Measured Details |
|---|---|---|
| **Server** | `CONTOSO-SQL14` | Windows Server 2019 Datacenter (`10.0.17763`), 2 cores, 3.9 GB RAM, 19 software items |
| **SQL Server** | `MSSQLSERVER` | SQL Server 2014 SP3 Express (`12.3.6024.0`), `OutOfSupport`, 2 user DBs (12 MB total), 17 logins, non-clustered |
| **Databases** | `ContosoOrders`, `ContosoArchive` | 6 MB each, compatibility level `120`, status `Online` |
| **Web Server** | IIS 10.0 | `ContosoOrders` (.NET 4.7.03190) and `Default Web Site` (.NET 4.7.03190) |

### Azure SQL Assessment (`contoso-orders-sql-sql`)

Sized `AsOnPremises` (confidence `100%`, updated `2026-12-04 19:02 UTC`) as part of application assessment `contoso-orders-sql`:

| Entity | Azure SQL Managed Instance | Azure SQL Database | SQL Server on Azure VM | Catalyst Recommendation |
|---|---|---|---|---|
| **Instance `MSSQLSERVER`** | **Suitable** (Warning: `TraceFlags`) | ConditionallySuitable (Warning: `TraceFlags`) | Suitable | **Azure SQL Managed Instance** (`PaaSPreferred`, `PaaSCentric`) |
| **Database `ContosoArchive`** | **Suitable** | ConditionallySuitable (Issue: `ServiceBroker`) | Suitable | **Azure SQL Managed Instance** |
| **Database `ContosoOrders`** | **Suitable** | ConditionallySuitable (Issues: `CrossDatabaseReferences`, `ServiceBroker`) | Suitable | **Azure SQL Managed Instance** |

### Migration Wave (`Wave1-WavePlan_contoso-orders-sql_PaaSPreferred`)

Generated via Catalyst's `generateWavePlan` and `createWavesFromPlan` (`PaaSPreferred`), reaching stage **`ReadyForExecution`** with 4 entities `Ready`:
- `MSSQLSERVER` -> **`SqlMI`** via **`AzureDatabaseMigrationService`** (`Replatform`)
- `ContosoOrders` & `Default Web Site` -> `AzureAppServiceManagedInstance` (`Replatform`, `Others`)
- `CONTOSO-SQL14` -> `Retire`

---

## Step 2: Application Code Insights (Modernize CLI)

**Source analysed:** `fredgis/contoso-orders` at tag **`legacy-2014`** (`349b9cc`, isolated git worktree matching IIS on `CONTOSO-SQL14`)
**Tool:** GitHub Copilot Modernize CLI `v1.0.95` (`modernize assess --source . --format markdown`, model `claude-haiku-5.5`, completed in 28 s at `19:20 UTC`)

| Finding | Severity | Occurrences | Affected Files |
|---|---|---|---|
| SQL database connection detected | Potential | 1 | `ContosoOrders\Web.config` |
| Local OS environment access detected | Potential | 1 | `ContosoOrders\App_Code\OrdersRepository.cs` |
| `System.Data.SqlClient` dependency detected | Optional | 31 | `ContosoOrders\App_Code\OrdersRepository.cs`, `Web.config` |
| Connection strings without configuration builders | Optional | 1 | `ContosoOrders\Web.config` |
| Static content detected | Optional | 1 | `ContosoOrders\ContosoOrders.csproj` |

**Why Step 2 alone is not enough:** Because Modernize CLI inspects application code without visibility into SQL Server internals, its standalone report (`index.md`) recommends **Azure SQL Database** by default. Combining Step 1 (Catalyst) and Step 2 (Modernize CLI) inside Step 3 prevents an incompatible target choice.

---

## Step 3: Target Decision and First Prerequisite Plan (SQL Skills)

### 3.1 `recommend-migration-path` (KB v3.15 / Rules v3.15)

**Inputs:** Catalyst discovery + Azure SQL assessment (`Step 1`), Modernize CLI code report (`Step 2`), and simulated Contoso IT manager / DBA interview answers (`config/customer-answers.json`: `ON_PREM`, `EOS_ESU`, `MANAGED_PAAS`, `OFFLINE` 1-hour Sunday window, RPO 0 / RTO 1 hour, `SIMPLE` recovery, `TDE_NOT_ENABLED`, `SYSADMIN_AVAILABLE`, `MIXED_AUTH` moving to Entra-only, `controlPlane: azure-migrate`).

| Dimension | Skill Decision |
|---|---|
| **Recommendation status** | `provisional` (confidence `low` pending 7-day performance baseline and Blob upload timing) |
| **Primary target** | **Azure SQL Managed Instance** (General Purpose indicated by stated answers; tier uncertified without baseline) |
| **Migration method** | **Azure DMS (offline)** (`P23`), orchestrated by **`azure-migrate`** (Azure Catalyst) |
| **Best alternative** | **SQL Server on Azure VM** via Azure DMS offline (`P25`), if SQL authentication must be retained or PaaS is relaxed |
| **Targets ruled out** | **Azure SQL Database** and **SQL database in Fabric** (`unsupported`: `CrossDatabaseReferences` and `ServiceBroker` reported by Catalyst) |
| **Targets set aside by preference** | Azure VMware Solution, Arc-enabled SQL MI, SQL container, Arc in-place (`MANAGED_PAAS` + `MIGRATE_NOW`) |
| **Methods ruled out** | **MI Link** (`SQL 2014 < 2016` and `Express` edition), **Transactional replication** (`publisher < 2016`), **LRS / DMS online** (`SIMPLE` recovery model, no log chain) |

### 3.2 First `generate-migration-prerequisite-plan` (Before Evidence)

Generated solely from `artifacts/03-recommendation.json` (Path `P23` + common `COM` checks):
- **Initial verdict:** **`blocked`** (1 confirmed `COM-001`, 1 not applicable `P23-007`, **1 missing `COM-009`**, 18 unknown).
- This establishes the exact gate list that Step 4 and Step 5 must close.

---

## Step 4: Code Modernization and Deployment (Modernize CLI)

**Plan created:** `to-azure` (`artifacts/04-modernization-plan/plan.md`), driven by a prompt generated from Step 3's SQL MI target (overriding Modernize CLI's default SQL Database suggestion) and Step 2's assessment (`--assess-file-path`).

| Task | Status | Key Code Changes |
|---|---|---|
| `001-transform-migration-sql-login-to-sqlmi-managed-identity` | **Success** | Replaced `System.Data.SqlClient` with `Microsoft.Data.SqlClient 6.0.2` and `Azure.Identity`; configured `Authentication=Active Directory Managed Identity`; stripped SQL login and password from `Web.config`; preserved `dbo.vCustomerHistory` three-part query and `.NET Framework 4.7.2` / MVC 5 |
| `002-security-cve-remediation` | **Success** | Scanned 41 NuGet packages; upgraded `System.Security.Cryptography.Pkcs` from `8.0.1` to `8.0.2`, remediating **CVE-2026-84008** (High) and **CVE-2026-70162** (Medium); 0 CVEs remaining |
| `003-deployment-appservice` | **Skipped (by design)** | Handled by `demo.ps1 -Phase Deploy` so Modernize CLI does not alter pre-provisioned Azure infrastructure |

- **Pull Request:** Kept **open** for demonstration on `fredgis/contoso-orders` ([PR #3](https://github.com/fredgis/contoso-orders/pull/3), `modernize/to-azure` -> `main`), while `main` remains untouched on `legacy-2014` (`349b9cc`).
- **Deployment & Easy Auth fix:** Built with MSBuild (`72 files, 5.1 MB`) and published to `fgicat-orders-pl7gxq` via Kudu Entra token (commit `763e163c`, adding `AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier` in `Global.cs` for App Service Entra Easy Auth).

---

## Step 5: Go Decision, Database Migration (DMS Offline), and Cutover

### 5.1 Go Decision (`generate-migration-prerequisite-plan` with Evidence)

`demo.ps1 -Phase Evidence` assembled **20 evidence records (19 verified, 1 reported)** with sha256 hashes from Catalyst (`EV-001`, `EV-002`), Modernize CLI Steps 2 & 4 (`EV-003`, `EV-019`), Prepare checks (`EV-004` to `EV-012`), rehearsals (`EV-013` to `EV-018`), and the cutover runbook (`EV-020`).

- **Verdict progression:** `blocked` -> **`unknown_requires_assessment`** (**0 missing**, **9 confirmed**, **4 not applicable**, **8 unknown**).
- **Human Go decision:** Recorded transparently in `05-freeze.json` (`go: "human decision (presenter)"`), accepting the 8 open governance / 7-day performance items for the demo window.

| Status | Count | Prerequisites |
|---|---|---|
| **Confirmed** | 9 | `COM-001`, `COM-002`, `COM-005`, `COM-006`, `COM-010`, `COM-011`, `COM-012`, `P23-001`, `P23-004`, `P23-006` *(9 confirmed in skill output; see JSON register)* |
| **Not applicable** | 4 | `P23-005` (no SHIR needed with Blob), `P23-007` (no TDE), `P23-009` (no SHIR), plus non-applicable overlay check |
| **Not established yet (open governance / baseline)** | 8 | `COM-003` (sizing sign-off), `COM-004` / `P23-003` (migration identity roles), `COM-007` (7-day perf baseline), `COM-008` / `P23-008` (signed change request), `COM-009` (full app switch sign-off), `P23-002` (formal exception sign-off) |

### 5.2 Live Cutover Execution Timeline (4 December 2026, UTC)

| Milestone | Timestamp (UTC) | Action & Verified Evidence |
|---|---|---|
| **Freeze** | `21:28:20Z` | Old IIS site switched to maintenance mode, background order generator `Disabled`, **`0` open SQL sessions** (`05-freeze.json`) |
| **Backup** | `21:29:35Z` | Full backups `WITH CHECKSUM` + `RESTORE VERIFYONLY` uploaded to private keyless `fgicatstpl7gxq/backups/` (`ContosoOrders`: 3.3 MB, LSN `69000000030400001`, 15,726 rows; `ContosoArchive`: 3.1 MB, LSN `44000000007200001`, 8,000 rows) (`05-backup.json`) |
| **Restore (DMS offline)** | `21:55:33Z` *(2 min 13 s)* | **Azure DMS offline** (`Microsoft.DataMigration/databaseMigrations`, `2025-06-30`) in `ContosoDMSDemo` with `authType: ManagedIdentity`: both `ContosoOrders` and `ContosoArchive` **`Succeeded`** and **`Online`** on `fgicat-sqlmi-pl7gxq` (`05-restore.json`) |
| **Switch over** | `22:06:23Z` | Entra Managed Identity access verified (`ContosoOrders`: read/write/execute; `ContosoArchive`: read); `app_offline.htm` removed; `/Home/Health` returned `ok` on **`Azure SQL Managed Instance` (`12.0.2000.8`)** (`05-cutover.json`) |

---

## Step 6: Post-Migration Data Validation (`validate-post-migration-data`)

**Profile:** `RowCount` (quiesced comparison, read-only queries executed inside `CONTOSO-SQL14` over the private network using Windows auth on SQL 2014 and a Microsoft Entra token on SQL MI; snapshot taken at `2026-12-04T22:21:14Z`).

| Database | Table | SQL Server 2014 (Frozen) | SQL Managed Instance | Difference | Status |
|---|---|---:|---:|---:|---|
| `ContosoOrders` | `dbo.Customers` | 200 | 200 | 0 | **Pass** |
| `ContosoOrders` | `dbo.Products` | 40 | 40 | 0 | **Pass** |
| `ContosoOrders` | `dbo.Orders` | 5,243 | 5,245 | **+2** | **Fail** |
| `ContosoOrders` | `dbo.OrderLines` | 10,243 | 10,245 | **+2** | **Fail** |
| `ContosoArchive` | `dbo.ArchivedOrders` | 8,000 | 8,000 | 0 | **Pass** |
| **Total** | **5 user tables** | **23,726** | **23,730** | **+4** | **Failed (quiesced rule)** |

### Interpretation and Operational Takeaway

- **All 5 user tables migrated cleanly** with zero missing or extra objects, and `ContosoArchive` (read-only to the website) matched `8,000 = 8,000` exactly.
- **Why `Orders` and `OrderLines` showed `+2` rows on SQL MI:** The new App Service website went live at `22:06:23Z`, and 2 test orders (each with 1 order line) were created live on the new website before the validation snapshot ran at `22:21:14Z`.
- **Governance proof:** Rather than silently passing, `validate-post-migration-data` flagged the exact `+2` divergence and withheld sign-off until the delta is explained and approved (or validation is executed immediately after Restore, before opening user writes).

---

## Security Posture & Reproducibility

- **Zero public database exposure:** Both `CONTOSO-SQL14` and `fgicat-sqlmi-pl7gxq` are private-only; backup storage `fgicatstpl7gxq` enforces `publicNetworkAccess: Disabled` and `allowSharedKeyAccess: false`.
- **Zero credentials in code or migration pipelines:** Website-to-SQL MI uses App Service Managed Identity; SQL MI-to-Blob uses SQL MI System-Assigned Managed Identity (`Storage Blob Data Reader`); DMS offline uses `authType: ManagedIdentity`.
- **Idempotent replay & rollback:** `demo.ps1 -Phase Reset` removes migrated databases and DMS tracking resources, reopens IIS on `CONTOSO-SQL14`, restores the "coming soon" page on App Service, and archives run evidence into `artifacts/runs/`.
