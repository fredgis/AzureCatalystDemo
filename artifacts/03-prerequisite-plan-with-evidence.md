> **Migration prerequisite plan — Azure SQL Managed Instance — Modern DMS Offline**
> **`unknown_requires_assessment`** · `0` blocker(s) missing · `10` blocker(s) unknown · `0` blocker(s) reported
> Prerequisite KB **`v1.11`** · path **`P23`** · target **`Azure SQL Managed Instance`** · evaluated **`2026-12-05T13:36:31Z`**

No blocker is known missing, but 10 blocking prerequisites remain unestablished: source version and edition floor, sizing, performance baseline, backup encryption, RPO, cutover sign-off, and the storage grant. This plan selects no target and changes no path.

**🧩 Route**

| | |
| --- | --- |
| Method path | `P23` — Azure SQL Managed Instance — Modern DMS Offline |
| Target family | Azure SQL Managed Instance |
| Platform overlays | none |

**📊 Readiness summary**

| Area | Confirmed | Reported | Missing | Unknown | Not applicable |
| --- | ---: | ---: | ---: | ---: | ---: |
| Common | 5 | 0 | 0 | 7 | 0 |
| P23 | 3 | 0 | 0 | 3 | 3 |
| Total | 8 | 0 | 0 | 10 | 3 |

No row is reported. EV-019 and EV-020 are reported records and confirm nothing.

**📋 Prerequisites**

| Area | Prerequisite | Status | Blocking | Owner | Evidence required | Official source |
| --- | --- | --- | :---: | --- | --- | --- |
| Common | COM-001 Source version, build, edition, OS | ❓ unknown | yes | SQL platform owner | Sanitized inventory export and version/build query | SQL Server migration overview |
| Common | COM-002 Feature and instance-object inventory | ✅ confirmed | yes | Database architect | Assessment export plus signed exception list · accepted: EV-001, EV-002 | Create an Azure SQL assessment |
| Common | COM-003 Region, tier, sizing and capacity | ❓ unknown | yes | Azure/Fabric platform owner | Approved sizing record and quota/capacity evidence | Azure SQL deployment options |
| Common | COM-004 Least-privilege roles | ❓ unknown | yes | Security owner | Sanitized role assignment and database permission export | Azure RBAC best practices |
| Common | COM-005 Routing, DNS and firewall validation | ✅ confirmed | yes | Network owner | Timestamped connectivity tests from each required hop · accepted: EV-007, EV-008, EV-015, EV-016 | Azure Architecture Framework — network security |
| Common | COM-006 Encryption and key inventory (conditional) | ❓ unknown | yes | Security and DBA owners | Certificate metadata, protected escrow reference and test-restore evidence; never include private keys | SQL Server encryption |
| Common | COM-007 Performance baseline and change rate | ❓ unknown | yes | Performance owner | Query Store/DMV baseline and measured transfer test | Query Store best practices |
| Common | COM-008 Downtime, RPO, RTO and go/no-go | ❓ unknown | yes | Business and service owners | Approved cutover acceptance criteria | Reliability in the Azure Well-Architected Framework |
| Common | COM-009 Connection and application dependencies | ❓ unknown | yes | Application owner | Sanitized dependency map and owner-approved switch plan | Azure SQL connectivity troubleshooting |
| Common | COM-010 Technical and business validation | ✅ confirmed | yes | Test lead | Approved test plan, expected results and sign-off roles · accepted: EV-017 | Monitor and tune SQL Server performance |
| Common | COM-011 Rollback method and decision point | ✅ confirmed | yes | Migration lead | Rehearsed rollback runbook and signed decision matrix · accepted: EV-018 | SQL Server backup and restore |
| Common | COM-012 Owners and evidence register | ✅ confirmed | no | Migration PM | Action register and evidence index | Operational Excellence checklist |
| P23 | P23-001 Provision target managed instance | ✅ confirmed | yes | Azure migration engineer | `az sql mi show` returning Succeeded, with tier, vCore count and subnet recorded · accepted: EV-004 | Create an Azure SQL Managed Instance |
| P23 | P23-002 Compatibility assessment, zero blocking findings | ❓ unknown | yes | Database architect | Assessment report showing zero blocking findings; instance-level T-SQL verified as applied to the target | SQL Server to Azure SQL MI migration overview |
| P23 | P23-003 Source sysadmin and migration-account roles | ✅ confirmed | yes | Security owner | `IS_SRVROLEMEMBER('sysadmin')` returning 1; `az role assignment list` for the migration identity · accepted: EV-005, EV-009 | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-004 One backup per file; Blob or SMB grant | ❓ unknown | yes | Storage owner | `RESTORE HEADERONLY` returning one backup set per file; share ACL or storage IAM export showing the service account with read and write | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-005 Self-hosted IR for on-prem SMB share | ➖ not applicable | yes | Network owner | Runtime status Running; firewall change record and `Test-NetConnection` results for TCP 443 and 445 | Self-hosted integration runtime for SQL Server migrations |
| P23 | P23-006 Register Microsoft.DataMigration | ✅ confirmed | yes | Azure migration engineer | `az provider show` returning `Registered` · accepted: EV-012 | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-007 TDE certificate migration | ➖ not applicable | yes | Database architect | `SELECT name FROM sys.certificates` on the target, before the migration activity starts | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-008 Outage window from migration start | ❓ unknown | yes | Business owner | Signed change request recording migration start as outage start; restore duration from a dry run | Supported database migration scenarios |
| P23 | P23-009 SHIR auto-update (recommended) | ➖ not applicable | no | Platform engineer | Runtime auto-update setting export | Self-hosted integration runtime for database migrations — Recommendations |

**🚧 Blocking actions**

1. COM-001 — Record the exact source version, build, edition and OS; confirm Express is a supported DMS backup source (SQL platform owner).
2. COM-003, COM-007 — Capture the 7-day performance baseline and a true peak change rate; size the General Purpose tier with an approved sizing record (performance and platform owners).
3. COM-004 — Export database permissions and complete the least-privilege review (security owner).
4. COM-006 — Record backup encryption and Always Encrypted status (security and DBA owners).
5. COM-008 — Restate RPO as a duration; approve cutover acceptance criteria and go/no-go authority (business owner).
6. COM-009 — Type the authentication model; complete the dependency map and owner-approved switch plan (application owner).
7. P23-002 — Resolve the TraceFlags warning, record zero blocking findings, and apply instance-level T-SQL to the target (database architect).
8. P23-004 — Export the storage grant for the SQL Server service account on the Blob container (storage owner).
9. P23-008 — Obtain a signed change request recording migration start as the outage start (business owner).

**❓ Remaining unknowns**

- `source_version`, `source_edition`, `source_os` — no P23 floor in the KB; Express not established as a DMS source; ESU status unknown (COM-001, P23-002).
- Sizing — target tier not sized; no approved sizing record; no numeric MI database limit in the KB (COM-003).
- Regional availability of MI and DMS in Sweden Central unverified; EV-004 states no region (COM-003).
- Target permissions — no database permission export or least-privilege review; EV-005 covers the migration identity only (COM-004).
- Storage grant — no IAM or share ACL export for the SQL Server service account; EV-005 names the migration identity (P23-004).
- TraceFlags warning open; target support not stated (P23-002). No record shows instance-level T-SQL applied to the target (P23-002).
- Backup encryption and Always Encrypted not stated; EV-010's outcome is not carried here (COM-006).
- Performance baseline UNKNOWN; "130 orders in 24 hours" is a daily total, not a peak rate (COM-007).
- RPO recorded as free text, not a typed duration; no acceptance criteria or go/no-go record (COM-008).
- `rto` typed as 1 hour; no signed change request (P23-008). EV-013 to EV-018 span about 12 minutes but come from the demo environment, so they are not a sized window.
- MIXED_AUTH not typed; no dependency map or owner-approved switch plan (COM-009).
- Advisor text says the target MI is not provisioned; EV-004 and EV-015 (both 2026-12-04) indicate it is. P23-001 is confirmed on the record; reconcile the Advisor text.
- EV-001 and EV-002 cite the same artifact and hash; EV-007, EV-009, EV-010 and EV-011 cite one connectivity file. Confirm each record type came from a distinct output.

**🧾 Assumptions and inherited Advisor facts**

- Inherited, not re-asked: target Azure SQL MI; method Azure DMS (offline); controlPlane azure-migrate; source SQL2014, Express, Windows Server 2012 or later; ON_PREM; 2 databases; region Sweden Central; targetAvailabilityDuringSync not-present; businessCutoverDowntime total-migration-time; TDE off.
- Path P23 resolves uniquely; no disambiguation question; no platform overlay applies.
- No question was asked in this run. Facts come from `knownFacts` and the evidence register; anything absent stays UNKNOWN.
- Question-to-row mappings are carried from the prior run. `questions.json` was not re-read, so the new applicability calls (P23-005 and P23-009 from AZURE_BLOB_STORAGE) must be checked against it.
- The skill's input, output and template contracts were read for rendering. The path catalog, knowledge base, questions and schemas were not read, so the prior run's row definitions are carried unchanged.
- Evidence is accepted on its stated status, type, date, origin, reference and supports list. Contents were not read and hashes were not recomputed, so confirmations rest on record metadata.
- All 18 verified records come from the demo environment (demo.ps1): they evidence the rehearsal, not a production source or target.
- Typed CONFIRMED statuses are stated facts. The skill makes no network calls, so none is Azure-side verification.
- Sign-off items have no record and stay residual on typed-answer rows: the signed exception list (COM-002), the approved test plan (COM-010), and the signed decision matrix (COM-011).
- The website hosting and the ASP.NET MVC 5 change are outside this database-only plan.
- Advisor versions (v3.15) are the Advisor's own; the prerequisite KB is v1.11 and the schema line is 1.0.

**➡️ Next actions**

1. Record the exact SQL Server version, build, edition and OS; confirm whether Express is a supported DMS backup source (COM-001, P23-002).
2. Capture the 7-day performance baseline and a true peak change rate; size the General Purpose tier with an approved sizing record (COM-007, COM-003).
3. Record backup encryption and Always Encrypted status, including the encryptor findings from the backup header check (COM-006).
4. Export database permissions and complete the least-privilege review; record target permissions as a typed status (COM-004).
5. Restate RPO as a duration; approve the cutover acceptance criteria and go/no-go authority (COM-008).
6. Type the authentication model; complete the dependency map and owner-approved switch plan; move the website SQL login to managed identity before cutover (COM-009).
7. Resolve the TraceFlags warning, record zero blocking findings, and apply instance-level T-SQL to the target (P23-002).
8. Export the storage grant for the SQL Server service account on the Blob container (P23-004).
9. Obtain a signed change request recording migration start as the outage start, sized from the dry-run restore (P23-008).
10. Reconcile the Advisor's "not provisioned" text with EV-004, then re-run this plan.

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
- [Self-hosted integration runtime for database migrations — Recommendations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime#recommendations) — verified 2026-08-13
- [Supported database migration scenarios](https://learn.microsoft.com/en-us/azure/dms/resource-scenario-status) — verified 2026-08-13
