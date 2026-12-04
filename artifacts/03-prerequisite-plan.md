> **Migration prerequisite plan — Azure SQL Managed Instance — Modern DMS Offline**
> **`blocked`** · `1` blocker(s) missing · `16` blocker(s) unknown · `0` blocker(s) reported
> Prerequisite KB **`v1.11`** · path **`P23`** · target **`Azure SQL Managed Instance`** · evaluated **`2026-12-04T20:08:31Z`**

Blocked: the website's SQL logins must move to managed identity for the Entra-only target (COM-009), and 16 blocking items are still unknown. This plan does not select or change the path.

**🧩 Route**

| | |
| --- | --- |
| Method path | `P23` — `Azure SQL Managed Instance — Modern DMS Offline` |
| Target family | `Azure SQL Managed Instance` |
| Platform overlays | none |

**📊 Readiness summary**

| Area | Confirmed | Reported | Missing | Unknown | Not applicable |
| --- | ---: | ---: | ---: | ---: | ---: |
| Common | 1 | 0 | 1 | 10 | 0 |
| P23 | 0 | 0 | 0 | 8 | 1 |
| Total | 1 | 0 | 1 | 18 | 1 |

Reported items: none. Evidence records: none. Every confirmed row rests on an inherited Advisor fact, which is a stated fact, not an Azure-side check.

**📋 Prerequisites**

| Area | Prerequisite | Status | Blocking | Owner | Evidence required | Official source |
| --- | --- | --- | :---: | --- | --- | --- |
| Common | COM-001 — Source version, build, edition, OS and location | ✅ confirmed | yes | SQL platform owner | Sanitized inventory export and version/build query | SQL Server migration overview |
| Common | COM-002 — Feature and instance-object inventory | ❓ unknown | yes | Database architect | Assessment export plus signed exception list | Create an Azure SQL assessment |
| Common | COM-003 — Target region, tier, sizing and capacity | ❓ unknown | yes | Azure/Fabric platform owner | Approved sizing record and quota/capacity evidence | Azure SQL deployment options |
| Common | COM-004 — Least-privilege source and target roles | ❓ unknown | yes | Security owner | Sanitized role assignment and database permission export | Azure RBAC best practices |
| Common | COM-005 — Routing, DNS and firewall validation | ❓ unknown | yes | Network owner | Timestamped connectivity tests from each required hop | Azure Architecture Framework — network security |
| Common | COM-006 — Encryption and key inventory (conditional) | ❓ unknown | yes | Security and DBA owners | Certificate metadata, protected escrow reference and test-restore evidence; never private keys | SQL Server encryption |
| Common | COM-007 — Performance baseline and change rate | ❓ unknown | yes | Performance owner | Query Store/DMV baseline and measured transfer test | Query Store best practices |
| Common | COM-008 — Downtime, RPO and RTO agreed | ❓ unknown | yes | Business and service owners | Approved cutover acceptance criteria | Reliability in the Azure Well-Architected Framework |
| Common | COM-009 — Application connections and switch sequence | ❌ missing | yes | Application owner | Sanitized dependency map and owner-approved switch plan | Azure SQL connectivity troubleshooting |
| Common | COM-010 — Validation plan | ❓ unknown | yes | Test lead | Approved test plan, expected results and sign-off roles | Monitor and tune SQL Server performance |
| Common | COM-011 — Rollback plan | ❓ unknown | yes | Migration lead | Rehearsed rollback runbook and signed decision matrix | SQL Server backup and restore |
| Common | COM-012 — Owners and evidence register | ❓ unknown | no | Migration PM | Action register and evidence index | Operational Excellence checklist |
| P23 | P23-001 — Target managed instance provisioned | ❓ unknown | yes | Azure migration engineer | `az sql mi show` returning `Succeeded`, with tier, vCores and subnet recorded | Create an Azure SQL Managed Instance |
| P23 | P23-002 — Compatibility assessment, zero blocking findings | ❓ unknown | yes | Database architect | Assessment report with zero blocking findings; instance-object scripts verified on target | SQL Server to Azure SQL MI migration overview |
| P23 | P23-003 — Source sysadmin and target roles | ❓ unknown | yes | Security owner | `IS_SRVROLEMEMBER('sysadmin')` returning 1; role assignment list for the migration identity | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-004 — One backup per file on SMB or Blob | ❓ unknown | yes | Storage owner | `RESTORE HEADERONLY` showing one set per file; share ACL or storage IAM export | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-005 — Self-hosted runtime for an on-prem SMB share (conditional) | ❓ unknown | yes | Network owner | Runtime Running in the DMS blade; `Test-NetConnection` results for TCP 443 and 445 | Self-hosted integration runtime for SQL Server migrations |
| P23 | P23-006 — Microsoft.DataMigration provider registered | ❓ unknown | yes | Azure migration engineer | `registrationState` returning `Registered` | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-007 — TDE certificate migration (conditional) | ➖ not applicable | yes | Database architect | Applies only if a database is TDE-protected; TDE is not enabled | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-008 — Outage window sized from migration start | ❓ unknown | yes | Business owner | Signed change request and dry-run restore duration | Supported database migration scenarios |
| P23 | P23-009 — Self-hosted runtime auto-update (recommended) | ❓ unknown | no | Platform engineer | Auto-update setting export showing enabled and scheduled | Self-hosted integration runtime — Recommendations |

**🚧 Blocking actions**

1. ❌ COM-009 — Move the website's SQL login to managed identity and confirm the data-access library supports Entra authentication. Evidence: dependency map and owner-approved switch plan.
2. ❓ COM-002 — Run the feature and instance-object inventory, including logins and jobs. Evidence: assessment export and signed exceptions.
3. ❓ COM-003 — Confirm Sweden Central availability, size the tier and capacity. Evidence: sizing record and quota evidence.
4. ❓ COM-004 — Assign target roles: Contributor on instance and storage, Reader on resource group. Evidence: role export.
5. ❓ COM-005 — Test routing and DNS from the migration runtime. Evidence: timestamped connectivity tests.
6. ❓ COM-006 — Inventory backup encryption and Always Encrypted; TDE is off.
7. ❓ COM-007 — Capture the performance baseline. Evidence: Query Store/DMV baseline.
8. ❓ COM-008 — Agree RPO and RTO against the offline method; rehearse the 1-hour window.
9. ❓ COM-010 — Define the validation plan with sign-off roles.
10. ❓ COM-011 — Define and rehearse the rollback plan.
11. ❓ P23-001 — Provision the target managed instance with tier, vCores and subnet.
12. ❓ P23-002 — Run the compatibility assessment and clear blocking findings.
13. ❓ P23-003 — Assign target-side roles; source sysadmin is Advisor-reported only.
14. ❓ P23-004 — Verify backup layout and storage access; test the Blob upload.
15. ❓ P23-005 — Confirm the backup landing zone; an SMB share needs a self-hosted runtime.
16. ❓ P23-006 — Register the Microsoft.DataMigration provider.
17. ❓ P23-008 — Sign the outage change and run a timed dry run.

**❓ Remaining unknowns**

- Performance baseline not measured; General Purpose is indicated, not certified — COM-007, COM-003.
- Blob HTTPS upload untested, speed unmeasured. The Advisor holds the DMS gate here, but no P23 row carries it.
- Backup landing zone not stated — decides whether a self-hosted runtime is needed (P23-005, P23-009).
- Target-side roles not stated — COM-004, P23-003.
- Network and DNS not validated — COM-005.
- RPO and RTO not verified against the method — COM-008.
- 1-hour Sunday cutover window not rehearsed — P23-008.
- Largest database is a band (UNDER_150_GB); the 6 MB remark is free text — COM-003.
- Sweden Central availability not verified (`regionAvailabilityConfirmed=false`) — COM-003.
- 17 logins, types not stated; DMS skips Windows logins unless enabled — COM-002.
- Catalyst TraceFlags warning unresolved — COM-002, P23-002.
- No P23 edition or version floor in the bundle; Express and SQL Server 2014 are taken as the Advisor's gate result — COM-001.
- Source build number not given — COM-001.
- SQL Server 2014 ESU enrolment unknown; outside the bundled rows (Advisor notes ESU Year 3 ends 13 July 2027).
- Entra support in the data-access library (System.Data.SqlClient) not verified — COM-009.
- Website hosting target not named; this plan covers the database only.
- Advisor control plane is `azure-migrate` while the path runs through DMS; the bundle adds no P23 control-plane rows.
- Cutover owner, validation and rollback not defined — COM-009, COM-010, COM-011, COM-012.
- Local OS environment access in the data-access code not evaluated.

**🧾 Assumptions and inherited Advisor facts**

- Non-interactive run: no question was put to the user; unanswered fields are UNKNOWN and listed under questionsAsked in the JSON.
- The Advisor output is context, not proof. Its source facts (SQL2014, Express, Windows, on-prem, 2 databases) are inherited as stated.
- Inherited, not verified: sysadmin available (source only), TDE not enabled, mixed SQL authentication, OFFLINE downtime, Sweden Central named.
- Entra-only policy on the target is firm (Advisor assumption), so mixed authentication requires remediation.
- `DMS (offline)` with an Azure SQL Managed Instance target resolves uniquely to P23; dms_migration_mode is OFFLINE.
- Both databases migrate to one managed instance (Advisor assumption); no CLR; SIMPLE recovery needs no log chain for offline DMS.
- The website stays on ASP.NET MVC 5 and .NET Framework 4.7.2; no framework upgrade.
- No overlay applies: P27 is AVS-only.
- Smart Bulk Copy (P22) is not selected. It is an archived community sample, not an Azure service or supported runtime.

**➡️ Next actions**

1. Run the HTTPS upload test to Azure Blob at the largest database size and record transfer speed.
2. Move the website's SQL login to managed identity and confirm Entra support in the data-access library (COM-009).
3. Confirm the backup landing zone, SMB share or Blob (P23-004, P23-005, P23-009).
4. Provision the target managed instance (P23-001), then run the compatibility assessment (P23-002).
5. Assign source and target roles and keep the export (COM-004, P23-003).
6. Test network and DNS from the migration runtime; confirm Sweden Central and size the tier (COM-005, COM-003).
7. Capture the performance baseline; inventory features, instance objects and logins (COM-007, COM-002).
8. Rehearse the timed offline DMS cutover against the 1-hour window; sign the outage change (P23-008, COM-008).
9. Define validation, rollback and cutover owner; register Microsoft.DataMigration (COM-010, COM-011, COM-009, COM-012, P23-006).
10. Rerun this plan with the recorded answers so each unknown can be resolved.

**🔗 Official source register**

- [SQL Server migration overview](https://learn.microsoft.com/en-us/data-migration/sql-server/overview) — verified 2026-08-13
- [Create an Azure SQL assessment](https://learn.microsoft.com/en-us/azure/migrate/how-to-create-azure-sql-assessment) — verified 2026-08-13
- [Azure SQL deployment options](https://learn.microsoft.com/en-us/azure/azure-sql/azure-sql-iaas-vs-paas-what-is-overview) — verified 2026-08-13
- [Azure RBAC best practices](https://learn.microsoft.com/en-us/azure/role-based-access-control/best-practices) — verified 2026-08-13
- [Azure Architecture Framework — network security](https://learn.microsoft.com/en-us/azure/well-architected/security/networking) — verified 2026-08-13
- [SQL Server encryption](https://learn.microsoft.com/en-us/sql/relational-databases/security/encryption/sql-server-encryption) — verified 2026-08-13
- [Query Store best practices](https://learn.microsoft.com/en-us/sql/relational-databases/performance/best-practice-with-the-query-store) — verified 2026-08-13
- [Reliability in the Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/reliability/) — verified 2026-08-13
- [Azure SQL connectivity troubleshooting](https://learn.microsoft.com/en-us/azure/azure-sql/database/troubleshoot-common-connectivity-issues) — verified 2026-08-13
- [Monitor and tune SQL Server performance](https://learn.microsoft.com/en-us/sql/relational-databases/performance/monitor-and-tune-for-performance) — verified 2026-08-13
- [SQL Server backup and restore](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/back-up-and-restore-of-sql-server-databases) — verified 2026-08-13
- [Operational Excellence checklist](https://learn.microsoft.com/en-us/azure/well-architected/operational-excellence/checklist) — verified 2026-08-13
- [Create an Azure SQL Managed Instance](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/instance-create-quickstart) — verified 2026-08-13
- [SQL Server to Azure SQL Managed Instance migration overview](https://learn.microsoft.com/en-us/data-migration/sql-server/managed-instance/overview) — verified 2026-08-13
- [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) — verified 2026-08-13
- [Self-hosted integration runtime for SQL Server migrations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime) — verified 2026-08-13
- [Supported database migration scenarios](https://learn.microsoft.com/en-us/azure/dms/resource-scenario-status) — verified 2026-08-13
- [Self-hosted integration runtime for database migrations — Recommendations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime#recommendations) — verified 2026-08-13
