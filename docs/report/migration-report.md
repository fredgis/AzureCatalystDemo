![An old server and its website move to Azure with Azure Catalyst, Modernize CLI and SQL skills](../media/banner.jpg)

# Contoso Orders: from SQL Server 2014 to Azure

*Live migration report. One private server, two databases and one website moved to Azure SQL Managed Instance and Azure App Service on 5 December 2026: 8 min 47 s offline and 12 min 45 s from freeze to validated. Three tools did the work, and each sees what the other two cannot.*

| Source | Target | Method | Run |
|---|---|---|---|
| `CONTOSO-SQL14`: Windows Server 2019, SQL Server 2014 SP3 Express, IIS 10, ASP.NET MVC 5 | Azure SQL Managed Instance `fgicat-sqlmi-pl7gxq` and App Service `fgicat-orders-pl7gxq`, Sweden Central | Azure DMS offline over private storage with no keys | 5 December 2026, all times UTC (discovery and assessment ran on 4 December). Contoso is a fictional customer; the Azure resources and every number below are real |

## Summary

Contoso Orders took its orders on one private Windows Server 2019 machine. That machine ran SQL Server 2014 Express, out of extended support since July 2024, next to an ASP.NET MVC 5 website whose SQL password sat in `Web.config`. Nobody had documented one more fact: a view in `ContosoOrders` reads `ContosoArchive` with a three-part name, which rules out Azure SQL Database.

On 5 December 2026 both databases and the website moved to Azure SQL Managed Instance and Azure App Service. The old site froze at 13:46:33 and the new website went live at 13:55:20, an offline window of 8 min 47 s. Azure DMS restored the databases in 3 min 00 s over a private storage account that has no keys. The validation snapshot at 13:59:18, 12 min 45 s after the freeze, matched all 23,814 rows across the 5 tables with 0 difference. The new website reaches its database with a managed identity, and the chain contains no password, storage key or SAS token.

### The result in numbers

| Measure | Result |
|---|---|
| Restore of both databases with Azure DMS offline | 3 min 00 s (13:49:07 to 13:52:07) |
| Offline window, freeze to new website live | 8 min 47 s (13:46:33 to 13:55:20), inside the agreed 1 hour window |
| Freeze to validated | 12 min 45 s (13:46:33 to 13:59:18), under 15 minutes |
| Rows matched, source against target | 23,814 of 23,814 in 5 tables, 0 difference |
| Credentials left in code, configuration or storage | 0 (managed identity on App Service, Entra tokens for storage access) |
| Known CVEs fixed | 2 on `System.Security.Cryptography.Pkcs` (1 High, 1 Medium), 0 left in 41 packages |
| Go decision | `unknown_requires_assessment` before and after the evidence, 0 missing, unknown items down from 20 to 10, human Go |
| Evidence | 18 of 20 records verified with sha256, 2 reported |

## The situation at Contoso

![Before: one server with IIS and SQL Server 2014](../media/architecture-before.svg)

*Figure 1. Before: everything on one private server, with a password in `Web.config`.*

Contoso Orders is an order-management site written in ASP.NET MVC 5 on .NET Framework 4.7.2. IIS 10 serves it from `CONTOSO-SQL14`, a Windows Server 2019 machine with 2 cores and 3.9 GB of memory that also hosts SQL Server. The databases are small, 6 MB each, and still busy: 130 new orders arrived in 24 hours, as measured on 4 December.

Three problems match the red markers in the diagram.

1. SQL Server 2014 SP3 Express left extended support in July 2024 and no longer receives security patches.
2. The website signs in as the SQL login `contoso_app`. In the repository the password is a placeholder, and the deployment writes the real one into `Web.config` on the server.
3. One server hosts IIS and SQL Server together, and a view joins the two databases.

> [!WARNING]
> **The trap.** `dbo.vCustomerHistory` in `ContosoOrders` reads `ContosoArchive.dbo.ArchivedOrders` with a three-part name, and Service Broker is enabled on both databases. A code scan does not report either, and Azure SQL Database supports neither. Catalyst rates SQL Database `ConditionallySuitable` for these two issues, and the SQL recommendation rules it `unsupported`.

```sql
CREATE VIEW dbo.vCustomerHistory AS
SELECT o.OrderId, o.CustomerId, o.OrderDate, o.Status, o.Total, CAST(0 AS bit) AS IsArchived
FROM dbo.Orders AS o
UNION ALL
SELECT a.OrderId, a.CustomerId, a.OrderDate, a.Status, a.Total, CAST(1 AS bit) AS IsArchived
FROM ContosoArchive.dbo.ArchivedOrders AS a;
```

Contoso set the terms of the move in an interview with its IT manager and DBA. The answers are simulated for this demo and live in `config/customer-answers.json`, the only hand-written input of the whole chain.

| Topic | Contoso's answer |
|---|---|
| Outage | One planned offline window of up to 1 hour, on a Sunday |
| Data loss | RPO 0: the source is frozen before the last backup, so no order is lost |
| Recovery | RTO 1 hour, on Azure or back on the old server after a rollback |
| Platform | Fully managed PaaS for the database and the website, in Sweden Central |
| Identity | Microsoft Entra authentication only on the target, so the website must stop using a SQL login |
| Scope | Keep ASP.NET MVC 5 on .NET Framework 4.7.2: no framework upgrade in this wave |

## Why no single tool could do this

Three layers share the work. [Azure Catalyst](https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview?view=migrate) sees and migrates what runs in production. [GitHub Copilot Modernize CLI](https://learn.microsoft.com/en-us/azure/developer/github-copilot-app-modernization/overview) reads and transforms source code. The [Microsoft SQL migration skills](https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration) (`microsoft-sql-migration`) decide and prove.

| Layer | Steps | What it sees and does | What it cannot do alone |
|---|---|---|---|
| Azure Catalyst (Azure Migrate) | 1 and 5 | Servers, SQL Server, databases, IIS, dependencies, performance and cost, with or without source code. Plans waves and runs Azure DMS offline | Read or change what the application code does with its connection |
| Modernize CLI (GitHub Copilot modernization) | 2 and 4 | .NET, Java and JS/TS code: `Web.config`, packages, OS calls, SQL authentication. Rewrites it for Azure and opens pull requests | See servers, IIS or anything inside SQL Server |
| SQL migration skills | 3, 5 (Go) and 6 | Nothing on their own. They take the Catalyst findings, the code report and the customer's answers, pick the target and method, check prerequisites before Go and compare data after cutover | Discover an estate or change a line of code |

Documentation for each tool:

- Azure Catalyst: <https://learn.microsoft.com/en-us/azure/migrate/migrate-services-overview?view=migrate>
- Modernize CLI: <https://learn.microsoft.com/en-us/azure/developer/github-copilot-app-modernization/overview>
- SQL migration skills: <https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration>

Asked the same four questions about the same estate, each tool gave a different answer.

| Question | Azure Catalyst | Modernize CLI | SQL skills |
|---|---|---|---|
| Where should the database go? | Managed Instance is `Suitable`. SQL Database is `ConditionallySuitable` (`CrossDatabaseReferences`, `ServiceBroker`) | Azure SQL Database, its default, because it cannot see inside SQL Server | Azure SQL Managed Instance via Azure DMS offline. SQL Database is `unsupported` |
| What must change in the code? | Out of scope | A plaintext SQL login and `System.Data.SqlClient`, 31 occurrences | Tracks the website's connection strings as open item `COM-009` for an Entra-only target |
| Can we start? | Provides the wave that runs the move | Out of scope | `unknown_requires_assessment` with 0 missing, then a human Go |
| Did the data arrive? | Runs DMS | Out of scope | Row counts per table: all 5 tables identical, 23,814 of 23,814 rows |

> [!IMPORTANT]
> **Why the combination matters.** Run alone on the source code, Modernize CLI picks Azure SQL Database as the target, with a directional estimate of about $57 a month. Catalyst alone flags the problem but has no link to the code that must change. Together, the two avoid a broken target: the Catalyst findings and the code report go into the SQL skills, which choose Managed Instance, and that choice goes back to Modernize CLI as the target of its plan.

## The six steps at a glance

![The demo in 6 steps: discover, read the code, decide, adapt the code, migrate, check](../media/architecture-flow.svg)

*Figure 2. Six steps, three tools. Each step reads only what the previous steps wrote.*

| Step | Tool | Produces | Time in this run |
|---|---|---|---|
| 1. Discover | Azure Catalyst | Inventory, Azure SQL assessment `contoso-orders-sql-sql`, wave plan | Assessment ready on 4 December at 19:02 |
| 2. Read the code | Modernize CLI | Code report with 5 findings | 39 s |
| 3. Decide | SQL skills | Recommendation and baseline prerequisite plan | 7 min 15 s and 7 min 47 s |
| 4. Adapt the code | Modernize CLI | Plan `to-azure`, two successful tasks, pull request #3 (4 December) | Replayed on 5 December: 1 min 13 s and 5 min 15 s |
| 5. Migrate | SQL skills, then Azure Catalyst and DMS | Go decision, freeze, backups, restore, cutover | 8 min 15 s for the Go skill, then 8 min 47 s from freeze to live |
| 6. Check | SQL skills | Row count validation report | 5 min 7 s |

The stage plan budgets 35 minutes. The last column shows what the live run took.

| UTC | What happened |
|---|---|
| 4 Dec 19:02 | The Azure SQL assessment `contoso-orders-sql-sql` is ready (Step 1) |
| 4 Dec 22:04 | The adapted code (commit `763e163c`) is deployed to App Service behind the "coming soon" page (Step 4) |
| 5 Dec 12:17 | Modernize CLI starts reading the code at tag `legacy-2014` (Step 2) |
| 12:23 | `recommend-migration-path` starts and settles on Managed Instance via DMS offline (Step 3) |
| 12:38 | The first prerequisite plan says `unknown_requires_assessment`, 0 missing (Step 3) |
| 12:57 | Modernize CLI plans `to-azure` again, then executes it from 13:02 (Step 4) |
| 13:36 | The evidence register feeds the Go plan: `unknown_requires_assessment`, 10 unknown (Step 5) |
| 13:46 | Freeze. The old site shows a maintenance page |
| 13:49 | Checksummed backups land in private storage |
| 13:52 | DMS has both databases Online on SQL Managed Instance |
| 13:55 | The new website goes live on Azure SQL Managed Instance |
| 13:59 | Row count snapshot for Step 6: 23,814 = 23,814 |

## Step 1: discover with Azure Catalyst

| Tool | Reads | Produces | Ready |
|---|---|---|---|
| Azure Catalyst | `CONTOSO-SQL14` through the appliance | Inventory, Azure SQL assessment, wave plan | 19:02 on 4 December |

Catalyst starts from what runs in production. The project `contoso-catalyst` lives in resource group `FGI-CATALYSTDEMO`. Its appliance, `CONTOSO-APPL` (10.10.2.10), sits in the customer network, reads `CONTOSO-SQL14` (10.10.1.10) over WinRM and SQL, and sends metadata out over HTTPS. It was installed with the Physical scenario, so it runs without the Azure guest agent, like a machine at a customer site.

| Layer | Discovered | Measured details |
|---|---|---|
| Server | `CONTOSO-SQL14` | Windows Server 2019 Datacenter (10.0.17763), 2 cores, 3.9 GB of memory, 19 software items |
| SQL Server | `MSSQLSERVER` | SQL Server 2014 Express, build 12.3.6024.0, `OutOfSupport`, 2 user databases (12 MB), 17 logins, not clustered |
| Databases | `ContosoOrders`, `ContosoArchive` | 6 MB each, compatibility level 120, `Online` |
| Web server | IIS 10 | `ContosoOrders` and `Default Web Site`, both .NET 4.7.03190 |

The Azure SQL assessment `contoso-orders-sql-sql` is sized `AsOnPremises` with 100% confidence. It rates every entity for Managed Instance and SQL Database:

| Entity | Azure SQL Managed Instance | Azure SQL Database |
|---|---|---|
| Instance `MSSQLSERVER` | Suitable (warning `TraceFlags`) | ConditionallySuitable (warning `TraceFlags`) |
| Database `ContosoArchive` | Suitable | ConditionallySuitable (`ServiceBroker`) |
| Database `ContosoOrders` | Suitable | ConditionallySuitable (`CrossDatabaseReferences`, `ServiceBroker`) |

At the instance level SQL Server on Azure VM is also Suitable, and Catalyst recommends Managed Instance for the `PaaSPreferred` and `PaaSCentric` strategies. It then generated the wave `Wave1-WavePlan_contoso-orders-sql_PaaSPreferred`, `ReadyForExecution`, which Step 5 drives.

> [!NOTE]
> **Guest discovery on a physical appliance.** The first script set the guest discovery switch to Automatic, the value used on VMware and Hyper-V appliances. A physical appliance expects Manual, and Catalyst answered with error 952 (`An invalid parameter 'Unknown' was passed`) on the dependency analysis of `CONTOSO-SQL14`. Turning the switch off and on in the configuration page put Manual back. Two minutes after the appliance VM restarted, Catalyst showed the software inventory, then SQL Server with both databases and the IIS sites. The `Appliance` phase now checks the setting on every run.

## Step 2: read the code with Modernize CLI

| Tool | Reads | Produces | Ready |
|---|---|---|---|
| Modernize CLI v1.0.95 | `contoso-orders` at tag `legacy-2014` | Code report, 5 findings | 12:17 on 5 December |

Modernize CLI scanned the website exactly as it runs on the old server: tag `legacy-2014` (commit `349b9cc`) in an isolated git worktree, never `main`. The command was `modernize assess --source . --format markdown` with Claude Haiku 5.5. The assessment task took 29 s, the wrapper 39 s.

| Finding | Criticality | Occurrences | Where |
|---|---|---|---|
| SQL database connection detected | Potential | 1 | `ContosoOrders\Web.config` |
| Local OS environment access detected | Potential | 1 | `ContosoOrders\App_Code\OrdersRepository.cs` |
| `System.Data.SqlClient` dependency detected | Optional | 31 | `OrdersRepository.cs`, `Web.config` |
| Connection strings without configuration builders | Optional | 1 | `ContosoOrders\Web.config` |
| Static content detected | Optional | 1 | `ContosoOrders.csproj` |

The report finds no mandatory blocker and rates the effort Medium. The connection string it flags is the one that ships with the 2014 code:

```xml
<add name="ContosoOrders"
     connectionString="Server=localhost;Database=ContosoOrders;User Id=contoso_app;Password=__APP_PASSWORD__;Connect Timeout=15"
     providerName="System.Data.SqlClient" />
```

Its dashboard also recommends Azure services. The table shows what this run did with each one.

| Modernize CLI recommends | What this run did |
|---|---|
| SQL Server to Azure SQL Database | Overridden in Step 3: Azure SQL Managed Instance |
| Plaintext credentials to Key Vault with managed identity | Managed identity only, so there is no secret left to store |
| Compute on App Service | The existing App Service (Windows) |
| Upgrade .NET Framework 4.7.2 to .NET 10 | Declined: Contoso keeps ASP.NET MVC 5 in this wave |
| Local file system to Blob Storage | Not changed in this wave |

> [!IMPORTANT]
> **What the code scan cannot see.** The report lists nothing about the cross-database view, and its service recommendation sends the database to Azure SQL Database. For a tool that only sees source code, that is a reasonable answer. Step 3 exists to correct it.

## Step 3: decide with the SQL skills

| Tool | Reads | Produces | Ready |
|---|---|---|---|
| `recommend-migration-path`, `generate-migration-prerequisite-plan` | Steps 1 and 2, plus the customer's answers | Recommendation and baseline plan | 7 min 15 s and 7 min 47 s |

`recommend-migration-path` (knowledge base v3.15) builds its profile from the Catalyst discovery and assessment, the Modernize CLI report and the interview, and nothing else. Every field says where it came from.

| Question | Decision | Why |
|---|---|---|
| Target | Azure SQL Managed Instance, General Purpose indicated | Managed PaaS is the stated model, and Managed Instance supports the cross-database view and Service Broker |
| Method | Azure DMS offline, orchestrated by the Catalyst waves (`controlPlane: azure-migrate`) | Fits the 1 hour Sunday window, needs no FULL recovery model and no log chain |
| Best alternative | SQL Server on Azure VM via native backup and restore | Wins only if the Blob upload path is blocked or "no OS or server to manage" is withdrawn |
| Ruled out as target | Azure SQL Database and SQL database in Fabric (`unsupported`) | Cross-database view and Service Broker on both databases, and Service Broker again on Fabric |
| Set aside | Azure VMware Solution, Arc-enabled SQL MI, SQL Server container, Arc in-place (`excluded_by_preference`) | No requirement asks for them |
| Ruled out as method | MI Link, Log Replay Service, DMS online | SQL Server 2014 is below 2016 and Express is not supported by MI Link. Both databases use the SIMPLE recovery model, so there is no log chain |

The recommendation carries its own caveats: status `provisional`, confidence `low`. No 7-day performance baseline exists, so the tier is indicated, not certified. Its largest risk: the Blob upload path and the 1 hour offline window are both untested.

The first prerequisite plan lists 21 items for path `P23` (Azure SQL Managed Instance, modern DMS offline). One is not applicable (`P23-007`, no TDE certificate to move) and 20 are unknown, none is confirmed and none is known missing, so the verdict is `unknown_requires_assessment`. The open items include `COM-009`: the website's connection strings and SQL login must move to managed identity for the Entra-only target. Step 4 does that work.

## Step 4: adapt the code with Modernize CLI

| Tool | Reads | Produces | Ready |
|---|---|---|---|
| Modernize CLI | Step 2 report, Step 3 target, `legacy-2014` worktree | Plan `to-azure`, pull request #3 | Built and deployed on 4 December, replayed on 5 December |

The plan prompt is built from the Step 3 recommendation. That is why Modernize CLI targets Managed Instance and not its own default. On 4 December the plan took 56 s and produced three tasks, and execution took 7 min 2 s.

| Task | Status | What changed |
|---|---|---|
| `001-transform-migration-sql-login-to-sqlmi-managed-identity` | Success | `Microsoft.Data.SqlClient` 6.0.2 replaces `System.Data.SqlClient`. The SQL login and password leave `Web.config`. The `dbo.vCustomerHistory` query, the `usp_CreateOrder` call and the three-part name stay as they were |
| `002-security-cve-remediation` | Success | 41 NuGet packages scanned, 2 CVEs found and fixed, 0 left |
| `003-deployment-appservice` | Skipped by design | `demo.ps1 -Phase Deploy` publishes the site, so Modernize CLI never touches pre-provisioned Azure resources |

The connection string now carries an identity instead of a secret. App Service supplies the real server name at runtime, so the repository holds neither a host name nor a password.

```diff
-    <!-- 2014-era configuration: a SQL login and its password, set by the deployment on the server. -->
     <add name="ContosoOrders"
-         connectionString="Server=localhost;Database=ContosoOrders;User Id=contoso_app;Password=__APP_PASSWORD__;Connect Timeout=15"
-         providerName="System.Data.SqlClient" />
+         connectionString="Server=tcp:placeholder-managed-instance.placeholder-zone.database.windows.net,1433;Database=ContosoOrders;Authentication=Active Directory Managed Identity;TrustServerCertificate=False;Connect Timeout=15"
+         providerName="Microsoft.Data.SqlClient" />
```

Two CVEs sat on `System.Security.Cryptography.Pkcs` 8.0.1, pulled in by `Microsoft.Data.SqlClient` 6.0.2. Both are .NET denial of service advisories. Pinning the package to 8.0.2 clears them.

| Advisory | CVE | Severity | Vulnerable range | Fixed in |
|---|---|---|---|---|
| GHSA-846f-f764-76mx | CVE-2026-84008 | High | 8.0.0 to 8.0.1 | 8.0.2 |
| GHSA-2fmv-rv2c-59x7 | CVE-2026-70162 | Medium | 8.0.0 to 8.0.1 | 8.0.2 |

The NuGet vulnerability API was unreachable from the host (TLS handshake failure), so the scan used the GitHub Advisory Database. It lists no first patched version for the 8.x line, and 8.0.2 is the next servicing release above the range. The Release build passes with MSBuild 17.14.

A rehearsal on 4 December found a third fix. `Microsoft.Data.SqlClient` 6.0.2 is built against Azure.Core 1.38 and Azure.Identity 1.11.4, and the package graph brings 1.46.1 and 1.14.0. On .NET Framework, without binding redirects the first managed identity sign-in throws a `FileLoadException`. The redirects are part of the branch.

> [!NOTE]
> **One line for Easy Auth.** App Service Entra Easy Auth fills the claims identity with `NameIdentifier` but not with the legacy ACS `identityprovider` claim, so `@Html.AntiForgeryToken()` throws an `InvalidOperationException` on the home page. The fix is one line in `Global.cs`. It was pushed on 4 December at 22:04:13 and deployed at 22:04:42, and the cutover on 5 December used that build.

```diff
 protected void Application_Start()
 {
+    // App Service Entra Easy Auth provides NameIdentifier without the legacy ACS identityprovider claim.
+    AntiForgeryConfig.UniqueClaimTypeIdentifier = ClaimTypes.NameIdentifier;
+
     ViewEngines.Engines.Clear();
```

On 5 December the chain ran again from Step 2. The new plan adds a baseline task and an integration test task, and execution stopped after the baseline: 19 frozen test cases, with `passUnitTests` false because the repository has no unit test project. The cutover used the code deployed on 4 December.

[Pull request #3](https://github.com/fredgis/contoso-orders/pull/3) (`modernize/to-azure` into `main`) is still open: 15 files, 524 lines added and 70 removed. `main` stays on `legacy-2014`, so the old server keeps its code until the customer decides to merge.

## Step 5: go, migrate and cut over

| Tool | Reads | Produces | Ready |
|---|---|---|---|
| SQL skills, then Azure Catalyst and DMS | Evidence register, Steps 1 to 4 | Go verdict, freeze, backups, restore, cutover | 13:36 Go, 13:55 live |

### The Go decision

`generate-migration-prerequisite-plan` ran a second time with an evidence register. `demo.ps1 -Phase Evidence` collected 20 records, 18 verified and 2 reported, each with a sha256: the Catalyst assessment and inventory (`EV-001`, `EV-002`), the Modernize CLI code report (`EV-003`), the Prepare checks (`EV-004` to `EV-012`), the rehearsal (`EV-013` to `EV-018`), the Step 4 switch plan (`EV-019`, reported) and the cutover runbook (`EV-020`, reported). The skill took 8 min 15 s.

| | Step 3 baseline | Step 5 with evidence |
|---|---:|---:|
| Verdict | `unknown_requires_assessment` | `unknown_requires_assessment` |
| Confirmed | 0 | 8 |
| Not applicable | 1 | 3 |
| Missing | 0 | 0 |
| Unknown | 20 | 10 |

Ten items stayed unknown, and none is known to be missing:

- `COM-001`: the exact source version, build, edition and OS, and confirmation that Express is a supported DMS backup source
- `COM-003` and `COM-007`: the 7-day performance baseline and an approved sizing record
- `COM-004`: the least-privilege review of database permissions
- `COM-006`: backup encryption and Always Encrypted status
- `COM-008`: RPO restated as a duration, and approved cutover acceptance criteria
- `COM-009`: the typed authentication model and an owner-approved switch plan
- `P23-002`: the `TraceFlags` warning resolved and instance-level T-SQL applied
- `P23-004`: an export of the storage grant for the SQL Server service account
- `P23-008`: a signed change request that counts the outage from migration start

The skill reports readiness, and a person says Go. The migration lead recorded `go: "human decision (presenter)"` in `05-freeze.json`, with the verdict beside it.

The rehearsal records (`EV-013` to `EV-018`) come from 4 December, when the databases were restored with Log Replay Service. The live run used Azure DMS offline, the method Step 3 had chosen.

### The cutover

![During the migration: the appliance, Catalyst, the backups and the code, step by step](../media/architecture-during.svg)

*Figure 3. During the migration. Both networks stay private, joined by VNet peering that stands in for the customer VPN.*

| UTC | Milestone | Verified result |
|---|---|---|
| 13:46:33 | Freeze | Maintenance page on the old IIS site, background order generator `Disabled`, 0 open SQL sessions, human Go recorded |
| 13:49:07 | Backup | Full backups `WITH CHECKSUM` and `RESTORE VERIFYONLY`, uploaded with an Entra token to the private storage account `fgicatstpl7gxq`, 2 min 34 s after the freeze |
| 13:50:28 | Databases created | Azure DMS offline creates both databases on `fgicat-sqlmi-pl7gxq` from private storage |
| 13:52:07 | Restore done | `ContosoOrders` (13:52:05) and `ContosoArchive` (13:52:07) `Online`, collation `SQL_Latin1_General_CP1_CI_AS`. The DMS offline restore took 3 min 00 s, 5 min 34 s after the freeze |
| 13:55:20 | Cutover | The website identity has read, write and execute on `ContosoOrders` and read on `ContosoArchive`. The "coming soon" page goes. `/Home/Health` answers `ok` on Azure SQL Managed Instance 12.0.2000.8, 8 min 47 s after the freeze |

The backups are two small files, each in its own folder.

| Database | File | Size | Tables and rows | Last LSN | sha256 (first 12) |
|---|---|---:|---:|---|---|
| `ContosoOrders` | `ContosoOrders_full_20261205134906.bak` | 3.47 MB | 4 tables, 15,814 rows | `73000000030400001` | `1ed809bbd076` |
| `ContosoArchive` | `ContosoArchive_full_20261205134906.bak` | 3.20 MB | 1 table, 8,000 rows | `45000000012800001` | `fa6dca0f2b74` |

> [!NOTE]
> **Why DMS runs through the API.** The portal wizard was blocked by the private, keyless storage account: public access is disabled and shared keys are off. The `Restore` phase calls Azure DMS directly (`Microsoft.DataMigration/databaseMigrations`, API `2025-06-30`, service `ContosoDMSDemo`). With `authType: ManagedIdentity`, SQL Managed Instance reads each backup folder itself, through its private endpoint, with its system-assigned identity (`Storage Blob Data Reader`). The restore needs no SAS token, storage key or self-hosted integration runtime.

```json
{
  "properties": {
    "kind": "SqlMi",
    "sourceDatabaseName": "ContosoOrders",
    "offlineConfiguration": { "offline": true, "lastBackupName": "ContosoOrders_full_20261205134906.bak" },
    "backupConfiguration": { "sourceLocation": { "fileStorageType": "AzureBlob", "azureBlob": {
      "authType": "ManagedIdentity",
      "identity": { "type": "SystemAssigned" },
      "blobContainerName": "backups/ContosoOrders",
      "storageAccountResourceId": "<storage account resource id>" } } }
  }
}
```

## Step 6: check with `validate-post-migration-data`

| Tool | Reads | Produces | Ready |
|---|---|---|---|
| `validate-post-migration-data` | Freeze, backup, restore and cutover artifacts, plus a row count snapshot | `06-validation.md` | 14:01 |

Both servers are private, so the `RowCount` queries ran inside `CONTOSO-SQL14`: Windows authentication on SQL Server 2014 and an Entra token on Managed Instance. The snapshot is from 13:59:18, 12 min 45 s after the freeze and 3 min 58 s after the website went live. The comparison is quiesced on the source, which has been frozen since 13:46:33.

| Database | Table | SQL Server 2014 (frozen) | SQL Managed Instance | Difference | Status |
|---|---|---:|---:|---:|---|
| `ContosoOrders` | `dbo.Customers` | 200 | 200 | 0 | Pass |
| `ContosoOrders` | `dbo.Products` | 40 | 40 | 0 | Pass |
| `ContosoOrders` | `dbo.Orders` | 5,287 | 5,287 | 0 | Pass |
| `ContosoOrders` | `dbo.OrderLines` | 10,287 | 10,287 | 0 | Pass |
| `ContosoArchive` | `dbo.ArchivedOrders` | 8,000 | 8,000 | 0 | Pass |
| Total | 5 user tables | 23,814 | 23,814 | 0 | Passed |

All 5 tables arrived with none missing or extra, and every count matches. The source totals equal the row totals taken at backup time (15,814 and 8,000), which supports the frozen reference.

> [!NOTE]
> **Reading the verdict.** The script snapshot passed with 0 difference across all 23,814 rows, and `validate-post-migration-data` still reports the wave as not signed off until a second read pass is captured, because the target has accepted writes since the cutover at 13:55:20.

> [!TIP]
> **Migration complete.** The databases are on SQL Managed Instance, the website is live on them, and every row matches the frozen source.

### Next steps

1. Capture a second read pass on both sides, so the wave can be signed off formally.
2. Reconcile the validation's `migratedAt` time (13:50:28, database creation) with the Online times of the restore (13:52:05 and 13:52:07).
3. Capture the 7-day performance baseline, so the General Purpose tier can be certified.
4. Review pull request #3.

## The result: passwordless PaaS on Azure

![After: App Service and SQL Managed Instance on a private network](../media/architecture-after.svg)

*Figure 4. After: App Service with a managed identity reaches SQL Managed Instance over a private network.*

The migration completed cleanly. Azure patches and backs up the instance, which holds both databases, so `dbo.vCustomerHistory` keeps working unchanged. The website runs on App Service behind Microsoft Entra Easy Auth, and it talks to the database over VNet integration with its system-assigned identity.

## Security and zero secrets

| Surface | Before | After |
|---|---|---|
| Database login | SQL login `contoso_app`, password in `Web.config` on the server | App Service managed identity, `Authentication=Active Directory Managed Identity` |
| Database network | Reachable on the server network | SQL Managed Instance with a private endpoint only and Entra authentication only |
| Backup storage | Not applicable | `publicNetworkAccess: Disabled` and `allowSharedKeyAccess: false`; access goes through Entra identities |
| Restore path | Not applicable | DMS with `authType: ManagedIdentity` and no integration runtime |
| Deployment | Not applicable | Kudu zip deploy with an Entra token instead of a publishing password |
| Website access | HTTP on the intranet | Microsoft Entra sign-in for tenant accounts, except the anonymous `/Home/Health` status page |
| Dependencies | 2 known CVEs on `System.Security.Cryptography.Pkcs` | 0 known CVEs in 41 packages |

## Play it again

![The cockpit: all 6 steps green with live architecture and Live CLI](../media/cockpit.png)

*Figure 5. The local cockpit during the run: the six steps, the live architecture and the Live CLI panel.*

One command rewinds the demo in about 2 minutes, without redeploying Azure resources:

```powershell
./scripts/demo.ps1 -Phase Reset
```

| Reset puts back | Reset keeps |
|---|---|
| `CONTOSO-SQL14` online with IIS and background order traffic | Azure infrastructure, Catalyst discovery, assessment and wave |
| `fgicat-sqlmi-pl7gxq` empty: migrated databases and DMS tracking deleted | The modernized App Service deployment, its managed identity and the SQL MI login |
| The "coming soon" page on App Service | Code insights, recommendation, prerequisite plans and the `artifacts/runs/<date>/` archive |

That is also the rollback. The cutover runbook sets a decision deadline 30 minutes into the window, and the old server stays stopped but intact for 30 days after a successful cutover. The rehearsal on 4 December rolled back at 11:56 and the old website answered again on SQL Server 2014 Express.

To rebuild the PDF from this run, use `python cockpit/tools/build-report-pdf.py`.

## Where the evidence lives

| Artifact | What it holds |
|---|---|
| [`artifacts/02-code-insights/`](../../artifacts/02-code-insights/index.md) | Modernize CLI code report |
| [`artifacts/03-recommendation.md`](../../artifacts/03-recommendation.md) | Target and method, with the Phase A trace |
| [`artifacts/03-prerequisite-plan.md`](../../artifacts/03-prerequisite-plan.md) | Baseline plan, verdict `unknown_requires_assessment` |
| [`artifacts/03-evidence/index.md`](../../artifacts/03-evidence/index.md) | 20 evidence records, 18 verified |
| [`artifacts/03-prerequisite-plan-with-evidence.md`](../../artifacts/03-prerequisite-plan-with-evidence.md) | The Go plan, verdict `unknown_requires_assessment` |
| [`artifacts/04-modernization-plan/`](../../artifacts/04-modernization-plan/plan.md) | Plan, tasks and baseline summary |
| [`artifacts/05-freeze.json`](../../artifacts/05-freeze.json) | Freeze and the human Go |
| [`artifacts/05-backup.json`](../../artifacts/05-backup.json) | File sizes, sha256, LSNs and row counts |
| [`artifacts/05-restore.json`](../../artifacts/05-restore.json) | DMS offline result |
| [`artifacts/05-cutover.json`](../../artifacts/05-cutover.json) | Website identity and health after cutover |
| [`artifacts/06-validation.md`](../../artifacts/06-validation.md) | Validation report and sign-off status |
| [`artifacts/chain.json`](../../artifacts/chain.json) | What each step read and wrote, by sha256 |
