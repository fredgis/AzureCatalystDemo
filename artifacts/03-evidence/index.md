# Evidence register

In short: 19 of 20 evidence records verified, built by `demo.ps1 -Phase Evidence` on 2026-12-04 20:45 UTC. [evidence.json](evidence.json) holds the same records in the format of the generate-migration-prerequisite-plan skill, and [prerequisite-request.json](prerequisite-request.json) the complete request for it.

## By prerequisite

| Prerequisite | Evidence | Still expected |
|---|---|---|
| COM-002 | EV-001 (verified), EV-002 (verified) |  |
| COM-003 | EV-004 (verified) |  |
| COM-004 | EV-005 (verified), EV-006 (verified) |  |
| COM-005 | EV-007 (verified), EV-008 (verified), EV-015 (verified), EV-016 (verified) |  |
| COM-006 | EV-010 (verified) |  |
| COM-007 | EV-011 (verified), EV-014 (verified), EV-015 (verified) | 7-day performance baseline in Azure Catalyst (current assessment is AsOnPremises) |
| COM-008 | EV-013 (verified), EV-020 (reported) | Presenter sign-off in the approval step of the wave |
| COM-009 | EV-003 (verified), EV-006 (verified), EV-016 (verified), EV-019 (verified) |  |
| COM-010 | EV-017 (verified), EV-020 (reported) |  |
| COM-011 | EV-018 (verified), EV-020 (reported) |  |
| COM-012 | EV-020 (reported) |  |
| P23-001 | EV-004 (verified) |  |
| P23-002 | EV-001 (verified), EV-002 (verified) |  |
| P23-003 | EV-005 (verified), EV-009 (verified) |  |
| P23-004 | EV-005 (verified), EV-010 (verified), EV-014 (verified) |  |
| P23-006 | EV-012 (verified) |  |
| P23-008 | EV-015 (verified) | Signed change request: the outage counts from the start of the migration |

## Records

| ID | What | Status | Collected (UTC) | File |
|---|---|---|---|---|
| EV-001 | Catalyst Azure SQL assessment contoso-orders-sql-sql (AsOnPremises, confidence 100%): SQL MI Suitable with 0 blocking issues; SQL Database ConditionallySuitable (CrossDatabaseReferences, ServiceBroker) | verified | 2026-12-04 19:02:00 | [recommend-profile.json](../03-input/recommend-profile.json) |
| EV-002 | Catalyst inventory (SQL Server 2014 Express Edition (64-bit), 2 user DBs, 17 logins, clustered=False) and DBA confirmation: no CLR, FILESTREAM, PolyBase, DTC, linked servers, SQL Agent or SSIS/SSRS/SSAS | verified | 2026-12-04 18:59:43 | [recommend-profile.json](../03-input/recommend-profile.json) |
| EV-003 | Step 2 code analysis on legacy-2014: inventoried Web.config connection string and System.Data.SqlClient usage | verified | 2026-12-04 18:20:02 | [report.json](../02-code-insights/repos/contoso-orders/report.json) |
| EV-004 | Instance Ready, GP_Gen5, 4 vCores, 64 GB, Freemium pricing, swedencentral, Entra-only True | verified | 2026-12-04 14:02:44 | [p23-001-instance.json](p23-001-instance.json) |
| EV-005 | Instance identity: Directory Readers, Storage Blob Data Reader on the backup storage; Azure migration user: Storage Blob Data Contributor and SQL MI Entra admin | verified | 2026-12-04 14:07:01 | [com-004-roles.json](com-004-roles.json) |
| EV-006 | Microsoft Entra login of the website managed identity on the instance | verified | 2026-12-04 14:04:28 | [com-004-website-login.json](com-004-website-login.json) |
| EV-007 | From the customer server: names resolve to private addresses, TCP 1433 open, Entra sign-in works, the instance reads a backup with its identity | verified | 2026-12-04 14:05:59 | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) |
| EV-008 | From the application host: the instance answers on 1433 | verified | 2026-12-04 14:06:53 | [com-005-connectivity-appservice.json](com-005-connectivity-appservice.json) |
| EV-009 | The account used on the source is sysadmin | verified | 2026-12-04 14:05:59 | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) |
| EV-010 | One backup set per file, with checksums, not encrypted (no TDE: Express edition) | verified | 2026-12-04 14:05:59 | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) |
| EV-011 | 130 new orders in 24 hours; databases of 6.3 MB and 6 MB | verified | 2026-12-04 14:05:59 | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) |
| EV-012 | Microsoft.DataMigration Registered | verified | 2026-12-04 14:07:01 | [p23-006-provider.json](p23-006-provider.json) |
| EV-013 | Freeze rehearsed: maintenance page, activity stopped, no user session left | verified | 2026-12-04 10:44:45 | [05-freeze.json](../runs/2026-12-04_1256/05-freeze.json) |
| EV-014 | Final backups taken with checksums, verified, one file per database in its own folder | verified | 2026-12-04 10:46:36 | [05-backup.json](../runs/2026-12-04_1256/05-backup.json) |
| EV-015 | Both databases online on the instance 5 minutes after the freeze started | verified | 2026-12-04 10:49:08 | [05-restore.json](../runs/2026-12-04_1256/05-restore.json) |
| EV-016 | The website signs in to the instance with its managed identity (no password) and reports Azure SQL Managed Instance | verified | 2026-12-04 10:51:05 | [05-cutover.json](../runs/2026-12-04_1256/05-cutover.json) |
| EV-017 | Same user tables and row counts on both sides: Passed | verified | 2026-12-04 10:53:21 | [06-validation-script.json](../runs/2026-12-04_1256/06-validation-script.json) |
| EV-018 | Rollback rehearsed: the old website answers again on SQL Server 2014 Express Edition, the migrated databases are deleted | verified | 2026-12-04 10:56:35 | [07-rollback.json](../runs/2026-12-04_1256/07-rollback.json) |
| EV-019 | Step 4, task 001-transform-migration-sql-login-to-sqlmi-managed-identity (success): Migrate ContosoOrders data access from a SQL login with a password to Azure SQL Managed Instance using the App Service managed identity. | verified | 2026-12-04 19:36:57 | [tasks.json](../04-modernization-plan/tasks.json) |
| EV-020 | Acceptance criteria (offline window up to 1 hour on a Sunday, RPO 0, RTO 1 hour, go/no-go owner), validation plan, rollback with its 30-minute deadline | reported | 2026-12-04 09:40:52 | [08-cutover-runbook.md](../../docs/08-cutover-runbook.md) |

Rehearsal used: `artifacts/runs/2026-12-04_1256`, 5 minutes from the freeze to the databases online.
