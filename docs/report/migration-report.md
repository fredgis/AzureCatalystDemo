# Contoso Orders: SQL Server 2014 to Azure migration report

> Sample project report · From the live run of 4 December 2026
> Source: `CONTOSO-SQL14` (Windows Server 2019, SQL Server 2014 SP3 Express, IIS 10 / ASP.NET MVC 5)
> Target: Azure SQL Managed Instance (`fgicat-sqlmi-pl7gxq`, Sweden Central, Entra-only) and Azure App Service (`fgicat-orders-pl7gxq`)
> Tools: Azure Catalyst · GitHub Copilot Modernize CLI · Microsoft SQL migration skills (`microsoft-sql-migration`)

---

## Summary

Contoso Orders is a two-database ASP.NET MVC 5 order-management application running on SQL Server 2014 SP3 Express, which left extended support in July 2024. This report records the live migration to Azure SQL Managed Instance and Azure App Service across all six phases, with the artifacts produced at each step.

| Metric | Outcome |
|---|---|
| Databases migrated | `ContosoOrders` (6 MB, 4 tables) and `ContosoArchive` (6 MB, 1 table), both `Online` on SQL Managed Instance |
| Target and method | Azure SQL Managed Instance via Azure DMS (offline) (`controlPlane: azure-migrate`), matching Catalyst and the SQL recommendation skill |
| Database restore time | 2 min 13 s in `ContosoDMSDemo` (`authType: ManagedIdentity` over private keyless Blob storage; no SAS, no storage keys, no SHIR) |
| Authentication | Plaintext SQL login removed from `Web.config`; App Service signs in with its Microsoft Entra Managed Identity |
| Security fixes | 2 CVEs patched (`System.Security.Cryptography.Pkcs` 8.0.1 to 8.0.2); private endpoints on SQL MI and storage; Entra Easy Auth on App Service |
| Prerequisite readiness | Moved from `blocked` (Step 3) to 13 of 21 settled and 0 missing (`unknown_requires_assessment`, Step 5 Go); human Go recorded by migration lead |
| Post-migration check | All 5 tables present (`Customers`, `Products`, `ArchivedOrders` match exactly); `Orders` and `OrderLines` showed +2 live orders written on SQL MI after cutover |

### How the three tools share the work

Three complementary layers cover the migration: **Azure Catalyst** sees and migrates what runs in production; **Modernize CLI** adapts the code when source is available; **SQL skills** decide and prove.

- **Azure Catalyst** (Steps 1 and 5) observes running servers, SQL Server, databases, IIS, dependencies, performance and cost even without source code, runs the Azure SQL assessment, and orchestrates waves and Azure DMS offline.
- **Modernize CLI** (Steps 2 and 4) inspects `.NET Framework 4.7.2` source (`legacy-2014`), replaces `System.Data.SqlClient` and plaintext credentials with Entra Managed Identity, patches CVEs, and opens a reviewable pull request without seeing inside SQL Server.
- **SQL migration skills** (Steps 3, 5 Go and 6) combine Catalyst findings, code analysis and customer answers to pick the target and method, verify sha256 prerequisite evidence before Go, and validate tables and row counts after cutover.

![The demo in 6 steps: discover, read the code, decide, adapt the code, migrate, check](../media/architecture-flow.svg)

---

## Architecture: before, during and after

### Before: single on-premises server at Contoso

One private server (`CONTOSO-SQL14`, `10.10.1.10`) hosts both IIS 10 (Contoso Orders) and SQL Server 2014 Express (`MSSQLSERVER`). A cross-database view (`dbo.vCustomerHistory`) in `ContosoOrders` reads `ContosoArchive` via a three-part name, and the website signs in with a plaintext SQL login stored in `Web.config`.

![Before: one server with IIS and SQL Server 2014](../media/architecture-before.svg)

### During the migration: private peered networks

The Azure Catalyst appliance (`CONTOSO-APPL`, `10.10.2.10`) inventories `CONTOSO-SQL14` over WinRM and uploads metadata to `contoso-catalyst`. Modernize CLI reads `contoso-orders` at tag `legacy-2014` and opens a pull request. At cutover, final checksummed backups move over the peered private network to keyless Blob storage (`fgicatstpl7gxq`), and Azure DMS restores both databases into `fgicat-sqlmi-pl7gxq` using SQL MI's managed identity.

![During the migration: Catalyst, Modernize CLI, SQL skills, private storage and SQL MI](../media/architecture-during.svg)

### After: passwordless PaaS on Azure

The modernized website runs on Azure App Service (`fgicat-orders-pl7gxq`) behind Microsoft Entra Easy Auth, connecting over VNet integration to Azure SQL Managed Instance (`fgicat-sqlmi-pl7gxq`) using its system-assigned managed identity. No passwords, SAS tokens or storage keys remain in code or configuration, and the cross-database view works unchanged.

![After: App Service with Entra Managed Identity connected to Azure SQL Managed Instance](../media/architecture-after.svg)

---

## Step 1: discovery and assessment (Azure Catalyst)

Project `contoso-catalyst` (resource group `FGI-CATALYSTDEMO`, region Sweden Central), appliance `CONTOSO-APPL` (physical server stack, registered via scripted configuration manager with guest discovery set to Manual).

### Discovered inventory

| Layer | Discovered asset | Measured details |
|---|---|---|
| Server | `CONTOSO-SQL14` | Windows Server 2019 Datacenter (`10.0.17763`), 2 cores, 3.9 GB RAM, 19 software items |
| SQL Server | `MSSQLSERVER` | SQL Server 2014 SP3 Express (`12.3.6024.0`), `OutOfSupport`, 2 user DBs (12 MB total), 17 logins, non-clustered |
| Databases | `ContosoOrders`, `ContosoArchive` | 6 MB each, compatibility level `120`, status `Online` |
| Web server | IIS 10.0 | `ContosoOrders` (.NET 4.7.03190) and `Default Web Site` (.NET 4.7.03190) |

### Azure SQL assessment (`contoso-orders-sql-sql`)

Sized `AsOnPremises` (confidence 100%, updated `2026-12-04 19:02 UTC`) inside application assessment `contoso-orders-sql`:

| Entity | Azure SQL Managed Instance | Azure SQL Database | SQL Server on Azure VM | Catalyst recommendation |
|---|---|---|---|---|
| Instance `MSSQLSERVER` | Suitable (Warning: `TraceFlags`) | ConditionallySuitable (Warning: `TraceFlags`) | Suitable | Azure SQL Managed Instance (`PaaSPreferred`, `PaaSCentric`) |
| Database `ContosoArchive` | Suitable | ConditionallySuitable (Issue: `ServiceBroker`) | Suitable | Azure SQL Managed Instance |
| Database `ContosoOrders` | Suitable | ConditionallySuitable (Issues: `CrossDatabaseReferences`, `ServiceBroker`) | Suitable | Azure SQL Managed Instance |

### Migration wave (`Wave1-WavePlan_contoso-orders-sql_PaaSPreferred`)

Created through Catalyst's `generateWavePlan` and `createWavesFromPlan` (`PaaSPreferred`), reaching `ReadyForExecution` with 4 ready entities: `MSSQLSERVER` mapped to `SqlMI` via `AzureDatabaseMigrationService` (`Replatform`), `ContosoOrders` and `Default Web Site` mapped to App Service (`Replatform`, `Others`), and `CONTOSO-SQL14` marked `Retire`.

---

## Step 2: application code insights (Modernize CLI)

Analysed `fredgis/contoso-orders` at tag `legacy-2014` (`349b9cc`, isolated git worktree matching IIS on `CONTOSO-SQL14`) with Modernize CLI `v1.0.95` (`modernize assess --source . --format markdown`, model `claude-haiku-5.5`, 28 s at `19:20 UTC`).

| Finding | Severity | Occurrences | Affected files |
|---|---|---|---|
| SQL database connection detected | Potential | 1 | `ContosoOrders\Web.config` |
| Local OS environment access detected | Potential | 1 | `ContosoOrders\App_Code\OrdersRepository.cs` |
| `System.Data.SqlClient` dependency detected | Optional | 31 | `ContosoOrders\App_Code\OrdersRepository.cs`, `Web.config` |
| Connection strings without configuration builders | Optional | 1 | `ContosoOrders\Web.config` |
| Static content detected | Optional | 1 | `ContosoOrders\ContosoOrders.csproj` |

When run on source code alone, Modernize CLI defaults to Azure SQL Database in `index.md` because it cannot see inside SQL Server. Combining Step 1 (Catalyst) and Step 2 (Modernize CLI) in Step 3 prevents selecting an incompatible target.

---

## Step 3: target decision and first prerequisite plan (SQL skills)

### 3.1 `recommend-migration-path` (KB v3.15 / rules v3.15)

Inputs: Catalyst discovery and Azure SQL assessment (Step 1), Modernize CLI code report (Step 2), and simulated Contoso IT manager / DBA interview answers (`config/customer-answers.json`: `ON_PREM`, `EOS_ESU`, `MANAGED_PAAS`, 1-hour Sunday `OFFLINE` window, RPO 0 / RTO 1 hour, `SIMPLE` recovery, `TDE_NOT_ENABLED`, `SYSADMIN_AVAILABLE`, `MIXED_AUTH` moving to Entra-only, `controlPlane: azure-migrate`).

| Dimension | Skill decision |
|---|---|
| Recommendation status | `provisional` (confidence `low` pending 7-day performance baseline and Blob upload timing) |
| Primary target | Azure SQL Managed Instance (General Purpose indicated by stated answers; tier uncertified without baseline) |
| Migration method | Azure DMS (offline) (`P23`), orchestrated by `azure-migrate` (Azure Catalyst) |
| Best alternative | SQL Server on Azure VM via Azure DMS offline (`P25`), if SQL authentication must stay or managed PaaS is relaxed |
| Targets ruled out | Azure SQL Database and SQL database in Fabric (`unsupported`: `CrossDatabaseReferences` and `ServiceBroker` reported by Catalyst) |
| Targets set aside by preference | Azure VMware Solution, Arc-enabled SQL MI, SQL container, Arc in-place (`MANAGED_PAAS` + `MIGRATE_NOW`) |
| Methods ruled out | MI Link (`SQL 2014 < 2016` and `Express` edition), transactional replication (`publisher < 2016`), LRS and DMS online (`SIMPLE` recovery model) |

### 3.2 First `generate-migration-prerequisite-plan` (before evidence)

Generated from `artifacts/03-recommendation.json` (Path `P23` plus common `COM` checks). Initial verdict: `blocked` (1 confirmed `COM-001`, 1 not applicable `P23-007`, 1 missing `COM-009` for the website authentication switch, 18 unknown).

---

## Step 4: code modernization and deployment (Modernize CLI)

Plan `to-azure` (`artifacts/04-modernization-plan/plan.md`) was generated from Step 3's SQL MI target (overriding Modernize CLI's default SQL Database target) and Step 2's code assessment (`--assess-file-path`).

| Task | Status | Code changes |
|---|---|---|
| `001-transform-migration-sql-login-to-sqlmi-managed-identity` | Success | Switched to `Microsoft.Data.SqlClient 6.0.2` and `Azure.Identity` with `Authentication=Active Directory Managed Identity`; removed SQL login and password from `Web.config`; kept `dbo.vCustomerHistory` three-part query and `.NET Framework 4.7.2` / MVC 5 |
| `002-security-cve-remediation` | Success | Scanned 41 NuGet packages; upgraded `System.Security.Cryptography.Pkcs` from `8.0.1` to `8.0.2`, resolving CVE-2026-84008 (High) and CVE-2026-70162 (Medium); 0 CVEs left |
| `003-deployment-appservice` | Skipped (by design) | Published by `demo.ps1 -Phase Deploy` so Modernize CLI does not modify pre-provisioned Azure resources |

Pull request [PR #3](https://github.com/fredgis/contoso-orders/pull/3) (`modernize/to-azure` -> `main`) stays open for live review while `main` remains on `legacy-2014`. `demo.ps1 -Phase Deploy` compiled the branch with MSBuild (72 files, 5.1 MB) and published to `fgicat-orders-pl7gxq` via Kudu Entra token (commit `763e163c`, adding `AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier` in `Global.cs` for App Service Entra Easy Auth).

---

## Step 5: Go decision, DMS offline restore and cutover

### 5.1 Go decision (`generate-migration-prerequisite-plan` with evidence)

`demo.ps1 -Phase Evidence` collected 20 evidence records (19 verified, 1 reported) with sha256 hashes from Catalyst (`EV-001`, `EV-002`), Modernize CLI Steps 2 and 4 (`EV-003`, `EV-019`), Prepare checks (`EV-004` to `EV-012`), rehearsals (`EV-013` to `EV-018`) and the cutover runbook (`EV-020`).

The verdict moved from `blocked` to `unknown_requires_assessment` (0 missing, 9 confirmed, 4 not applicable, 8 unknown). The migration lead recorded a human Go decision in `05-freeze.json` (`go: "human decision (presenter)"`), accepting the 8 open governance and 7-day baseline items for the demo window.

| Status | Count | Prerequisites |
|---|---|---|
| Confirmed | 9 | `COM-001`, `COM-002`, `COM-005`, `COM-006`, `COM-010`, `COM-011`, `COM-012`, `P23-001`, `P23-004`, `P23-006` (9 confirmed in skill output; see JSON register) |
| Not applicable | 4 | `P23-005` (no SHIR needed with Blob), `P23-007` (no TDE), `P23-009` (no SHIR), plus non-applicable overlay |
| Not established yet | 8 | `COM-003` (sizing sign-off), `COM-004` / `P23-003` (migration identity roles), `COM-007` (7-day perf baseline), `COM-008` / `P23-008` (signed change request), `COM-009` (full app switch sign-off), `P23-002` (exception sign-off) |

### 5.2 Live cutover timeline (4 December 2026, UTC)

| Milestone | Timestamp (UTC) | Verified result |
|---|---|---|
| Freeze | `21:28:20Z` | Old IIS site switched to maintenance mode, background order generator `Disabled`, `0` open SQL sessions (`05-freeze.json`) |
| Backup | `21:29:35Z` | Full backups `WITH CHECKSUM` and `RESTORE VERIFYONLY` uploaded to private keyless `fgicatstpl7gxq/backups/` (`ContosoOrders`: 3.3 MB, LSN `69000000030400001`, 15,726 rows; `ContosoArchive`: 3.1 MB, LSN `44000000007200001`, 8,000 rows) (`05-backup.json`) |
| Restore (DMS offline) | `21:55:33Z` (2 min 13 s) | Azure DMS offline (`Microsoft.DataMigration/databaseMigrations`, `2025-06-30`) in `ContosoDMSDemo` with `authType: ManagedIdentity`: `ContosoOrders` and `ContosoArchive` `Succeeded` and `Online` on `fgicat-sqlmi-pl7gxq` (`05-restore.json`) |
| Switch over | `22:06:23Z` | Entra Managed Identity access verified (`ContosoOrders`: read/write/execute; `ContosoArchive`: read); `app_offline.htm` removed; `/Home/Health` returned `ok` on Azure SQL Managed Instance (`12.0.2000.8`) (`05-cutover.json`) |

---

## Step 6: post-migration data validation (`validate-post-migration-data`)

Profile: `RowCount` (quiesced comparison, read-only queries run inside `CONTOSO-SQL14` over the private network using Windows auth on SQL 2014 and a Microsoft Entra token on SQL MI, snapshot at `2026-12-04T22:21:14Z`).

| Database | Table | SQL Server 2014 (frozen) | SQL Managed Instance | Difference | Status |
|---|---|---:|---:|---:|---|
| `ContosoOrders` | `dbo.Customers` | 200 | 200 | 0 | Pass |
| `ContosoOrders` | `dbo.Products` | 40 | 40 | 0 | Pass |
| `ContosoOrders` | `dbo.Orders` | 5,243 | 5,245 | +2 | Fail |
| `ContosoOrders` | `dbo.OrderLines` | 10,243 | 10,245 | +2 | Fail |
| `ContosoArchive` | `dbo.ArchivedOrders` | 8,000 | 8,000 | 0 | Pass |
| Total | 5 user tables | 23,726 | 23,730 | +4 | Failed (quiesced rule) |

### What the +2 delta shows

All 5 user tables migrated with no missing or extra objects, and read-only `ContosoArchive` matched `8,000 = 8,000`. The +2 rows in `Orders` and `OrderLines` came from 2 orders created on the live App Service website after cutover (`22:06:23Z`) and before the validation snapshot (`22:21:14Z`). Under quiesced rules, `validate-post-migration-data` flags that exact delta and withholds wave sign-off until an approver records an exception or validation runs before opening write traffic.

---

## Security and reproducibility

Both `CONTOSO-SQL14` and `fgicat-sqlmi-pl7gxq` are private-only, and backup storage `fgicatstpl7gxq` enforces `publicNetworkAccess: Disabled` and `allowSharedKeyAccess: false`. No credentials sit in code or migration pipelines: App Service connects to SQL MI with its managed identity, SQL MI reads Blob storage with its system-assigned managed identity (`Storage Blob Data Reader`), and DMS offline runs with `authType: ManagedIdentity`. Running `demo.ps1 -Phase Reset` deletes migrated databases and DMS tracking resources, reopens IIS on `CONTOSO-SQL14`, puts the "coming soon" page back on App Service, and archives run files in `artifacts/runs/`.