# Evidence register

In short: 15 of 16 evidence records verified, built by `demo.ps1 -Phase Evidence` on 2026-12-04 15:08 UTC. [evidence.json](evidence.json) holds the same records in the format of the generate-migration-prerequisite-plan skill, and [prerequisite-request.json](prerequisite-request.json) the complete request for it.

## By prerequisite

| Prerequisite | Evidence | Still expected |
|---|---|---|
| COM-002 | - | Azure SQL assessment in Azure Catalyst |
| COM-003 | EV-001 (verified) |  |
| COM-004 | EV-002 (verified), EV-003 (verified) | Roles of the Catalyst migration identity, once the project exists |
| COM-005 | EV-004 (verified), EV-005 (verified), EV-012 (verified), EV-013 (verified) |  |
| COM-006 | EV-007 (verified) |  |
| COM-007 | EV-008 (verified), EV-011 (verified), EV-012 (verified) | Performance history collected by Azure Catalyst |
| COM-008 | EV-010 (verified), EV-016 (reported) | Presenter sign-off in the approval step of the wave |
| COM-009 | EV-003 (verified), EV-013 (verified) |  |
| COM-010 | EV-014 (verified), EV-016 (reported) |  |
| COM-011 | EV-015 (verified), EV-016 (reported) |  |
| COM-012 | EV-016 (reported) |  |
| P23-001 | EV-001 (verified) |  |
| P23-002 | - | Azure SQL assessment in Azure Catalyst |
| P23-003 | EV-006 (verified) | Roles of the Catalyst migration identity, once the project exists |
| P23-004 | EV-002 (verified), EV-007 (verified), EV-011 (verified) |  |
| P23-006 | EV-009 (verified) |  |
| P23-008 | EV-012 (verified) | Signed change request: the outage counts from the start of the migration |

## Records

| ID | What | Status | Collected (UTC) | File |
|---|---|---|---|---|
| EV-001 | Instance Ready, GP_Gen5, 4 vCores, 64 GB, Freemium pricing, swedencentral, Entra-only True | verified | 2026-12-04 15:02:44 | [p23-001-instance.json](p23-001-instance.json) |
| EV-002 | Instance identity: Directory Readers, Storage Blob Data Reader on the backup storage | verified | 2026-12-04 15:07:01 | [com-004-roles.json](com-004-roles.json) |
| EV-003 | Microsoft Entra login of the website managed identity on the instance | verified | 2026-12-04 15:04:28 | [com-004-website-login.json](com-004-website-login.json) |
| EV-004 | From the customer server: names resolve to private addresses, TCP 1433 open, Entra sign-in works, the instance reads a backup with its identity | verified | 2026-12-04 15:05:59 | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) |
| EV-005 | From the application host: the instance answers on 1433 | verified | 2026-12-04 15:06:53 | [com-005-connectivity-appservice.json](com-005-connectivity-appservice.json) |
| EV-006 | The account used on the source is sysadmin | verified | 2026-12-04 15:05:59 | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) |
| EV-007 | One backup set per file, with checksums, not encrypted (no TDE: Express edition) | verified | 2026-12-04 15:05:59 | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) |
| EV-008 | 130 new orders in 24 hours; databases of 6.3 MB and 6 MB | verified | 2026-12-04 15:05:59 | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) |
| EV-009 | Microsoft.DataMigration Registered | verified | 2026-12-04 15:07:01 | [p23-006-provider.json](p23-006-provider.json) |
| EV-010 | Freeze rehearsed: maintenance page, activity stopped, no user session left | verified | 2026-12-04 11:44:45 | [05-freeze.json](../runs/2026-12-04_1256/05-freeze.json) |
| EV-011 | Final backups taken with checksums, verified, one file per database in its own folder | verified | 2026-12-04 11:46:36 | [05-backup.json](../runs/2026-12-04_1256/05-backup.json) |
| EV-012 | Both databases online on the instance 5 minutes after the freeze started | verified | 2026-12-04 11:49:08 | [05-restore.json](../runs/2026-12-04_1256/05-restore.json) |
| EV-013 | The website signs in to the instance with its managed identity (no password) and reports Azure SQL Managed Instance | verified | 2026-12-04 11:51:05 | [05-cutover.json](../runs/2026-12-04_1256/05-cutover.json) |
| EV-014 | Same user tables and row counts on both sides: Passed | verified | 2026-12-04 11:53:21 | [06-validation-script.json](../runs/2026-12-04_1256/06-validation-script.json) |
| EV-015 | Rollback rehearsed: the old website answers again on SQL Server 2014 Express Edition, the migrated databases are deleted | verified | 2026-12-04 11:56:35 | [07-rollback.json](../runs/2026-12-04_1256/07-rollback.json) |
| EV-016 | Acceptance criteria (offline window up to 1 hour on a Sunday, RPO 0, RTO 1 hour, go/no-go owner), validation plan, rollback with its 30-minute deadline | reported | 2026-12-04 10:40:52 | [08-cutover-runbook.md](../../docs/08-cutover-runbook.md) |

Rehearsal used: `artifacts/runs/2026-12-04_1256`, 5 minutes from the freeze to the databases online.
