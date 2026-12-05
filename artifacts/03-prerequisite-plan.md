> **Migration prerequisite plan — Azure SQL Managed Instance: Modern DMS Offline**
> **`unknown_requires_assessment`** · `0` blocker(s) missing · `18` blocker(s) unknown · `0` blocker(s) reported
> Prerequisite KB **`v1.11`** · path **`P23`** · target **`Azure SQL Managed Instance`** · evaluated **`2026-12-05T12:39:02Z`**

Not ready for a go decision: no blocker is known missing, but 18 blocking prerequisites are unknown, and the plan cannot reach `ready` until they are assessed.

**🧩 Route**

| | |
| --- | --- |
| Method path | `P23` — Azure SQL Managed Instance — Modern DMS Offline |
| Target family | `Azure SQL Managed Instance` |
| Platform overlays | none |

**📊 Readiness summary**

| Area | Confirmed | Reported | Missing | Unknown | Not applicable |
| --- | ---: | ---: | ---: | ---: | ---: |
| Common | 0 | 0 | 0 | 12 | 0 |
| P23 | 0 | 0 | 0 | 8 | 1 |
| **Total** | **0** | **0** | **0** | **20** | **1** |

No prerequisite is confirmed. Nothing was verified, and the Advisor's self-reported flags do not count as evidence.

**📋 Prerequisites**

| Area | Prerequisite | Status | Blocking | Owner | Evidence required | Official source |
| --- | --- | --- | :---: | --- | --- | --- |
| Common | COM-001 — Exact source version, build, edition, OS and location against the support floor | ❓ unknown | yes | SQL platform owner | Sanitized inventory export and version/build query | SQL Server migration overview |
| Common | COM-002 — Database-feature and instance-object inventory | ❓ unknown | yes | Database architect | Assessment export plus signed exception list | Create an Azure SQL assessment |
| Common | COM-003 — Target subscription, region, tier, capacity and limits | ❓ unknown | yes | Azure/Fabric platform owner | Approved sizing record and quota/capacity evidence | Azure SQL deployment options |
| Common | COM-004 — Least-privilege source, target and Azure roles | ❓ unknown | yes | Security owner | Sanitized role assignment and permission export | Azure RBAC best practices |
| Common | COM-005 — End-to-end routing, DNS and firewall validation | ❓ unknown | yes | Network owner | Timestamped connectivity tests from each hop | Azure Architecture Framework — network security |
| Common | COM-006 — Encryption and key inventory (conditional) | ❓ unknown | yes | Security and DBA owners | Certificate metadata, escrow reference, test-restore evidence | SQL Server encryption |
| Common | COM-007 — Performance baseline and change rate | ❓ unknown | yes | Performance owner | Query Store/DMV baseline and measured transfer test | Query Store best practices |
| Common | COM-008 — Downtime, RPO, RTO and go/no-go authority | ❓ unknown | yes | Business and service owners | Approved cutover acceptance criteria | Reliability in the Azure Well-Architected Framework |
| Common | COM-009 — Connection, driver and application dependency inventory | ❓ unknown | yes | Application owner | Sanitized dependency map and owner-approved switch plan | Azure SQL connectivity troubleshooting |
| Common | COM-010 — Technical and business validation | ❓ unknown | yes | Test lead | Approved test plan, expected results and sign-off roles | Monitor and tune SQL Server performance |
| Common | COM-011 — Rollback method and decision point | ❓ unknown | yes | Migration lead | Rehearsed rollback runbook and signed decision matrix | SQL Server backup and restore |
| Common | COM-012 — Owner and evidence register for every gap | ❓ unknown | no | Migration PM | Action register and evidence index | Operational Excellence checklist |
| P23 | P23-001 — Target Managed Instance provisioned with tier, vCores and subnet | ❓ unknown | yes | Azure migration engineer | `az sql mi show` returning `provisioningState: Succeeded` | Create an Azure SQL Managed Instance |
| P23 | P23-002 — Compatibility assessment with zero blocking findings | ❓ unknown | yes | Database architect | Assessment report with zero blocking findings; instance-object scripts applied | SQL Server to Azure SQL Managed Instance migration overview |
| P23 | P23-003 — Source `sysadmin` and target Contributor/Reader roles | ❓ unknown | yes | Security owner | `IS_SRVROLEMEMBER` or `HAS_PERMS_BY_NAME` check; `az role assignment list` | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-004 — One backup per file on SMB share or Blob container | ❓ unknown | yes | Storage owner | `RESTORE HEADERONLY` output; share ACL or storage IAM export | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-005 — Dedicated self-hosted integration runtime (conditional on SMB) | ❓ unknown | yes | Network owner | Runtime Running status; `Test-NetConnection` results for TCP 443 and 445 | Self-hosted integration runtime for SQL Server migrations |
| P23 | P23-006 — `Microsoft.DataMigration` provider registered | ❓ unknown | yes | Azure migration engineer | `registrationState` returns `Registered` | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-007 — TDE certificate migrated (conditional on TDE) | ➖ not applicable | yes | Database architect | `sys.certificates` check on the target | Migrate databases at scale using Azure PowerShell and CLI |
| P23 | P23-008 — Outage window sized from migration start | ❓ unknown | yes | Business owner | Signed change request; dry-run restore duration | Supported database migration scenarios |
| P23 | P23-009 — Integration runtime auto-update (recommended) | ❓ unknown | no | Platform engineer | Auto-update setting export | Self-hosted integration runtime for database migrations — Recommendations |

**🚧 Blocking actions**

1. COM-001 — Record the exact build, edition and OS; settle whether Express is a supported DMS source (SQL platform owner).
2. COM-002 — Run the feature and instance-object inventory, including logins by type, jobs, credentials and linked servers (database architect).
3. COM-003 — Size the target tier and vCores, and confirm Managed Instance and DMS availability in Sweden Central (Azure platform owner).
4. COM-004 — Grant and export Contributor on the instance and storage and Reader on the resource group (security owner).
5. COM-005 — Test routing and DNS from the DMS runtime and keep timestamped results (network owner).
6. COM-006 — Confirm backup encryption and Always Encrypted status; TDE is off (security and DBA owners).
7. COM-007 — Capture a 7-day baseline with change rate and a measured transfer test (performance owner).
8. COM-008 — Agree RPO and RTO in writing and test them against the offline method (business owner).
9. COM-009 — Inventory connection strings and move the website SQL login to managed identity before cutover (application owner).
10. COM-010 — Write the technical and business validation plan with sign-off roles (test lead).
11. COM-011 — Write the rollback runbook with the last reversible point and decision deadline, then rehearse it (migration lead).
12. P23-001 — Provision the target Managed Instance and record tier, vCores and subnet with `az sql mi show` (Azure migration engineer).
13. P23-002 — Run the compatibility assessment to zero blocking findings and resolve the Catalyst TraceFlags warning (database architect).
14. P23-003 — Evidence the source `sysadmin` check and the target Contributor and Reader assignments (security owner).
15. P23-004 — Choose SMB or Blob staging, keep one backup per file, and prove the Blob upload path (storage owner).
16. P23-005 — If SMB is chosen, install the dedicated integration runtime and prove TCP 443 and 445 (network owner).
17. P23-006 — Register `Microsoft.DataMigration` and show `Registered` (Azure migration engineer).
18. P23-008 — Sign the change request that starts the outage at migration start, backed by a dry run (business owner).

**❓ Remaining unknowns**

- `source_edition` EXPRESS — not established as a supported DMS source. The KB gives no version, build or OS floor for P23, so `source_version` SQL2014 and `source_os` also stay unknown (COM-001, P23-002).
- `target_tier` General Purpose — indicated but not sized; no performance baseline exists (COM-003, P23-001).
- `largest_database_size_gb` — only the band UNDER_150_GB was given; a gigabyte figure is needed (COM-003).
- `target_region` Sweden Central — named, but regional availability of Managed Instance and DMS is unverified (COM-003).
- `database_count` 2 — carried, but the KB gives no numeric Managed Instance limit to test it against (COM-003).
- `target_permissions` — Contributor on the instance and storage and Reader on the resource group are not stated (COM-004, P23-003, P23-006).
- `network_path_status` and `dns_status` — routing and DNS from the DMS runtime are not validated (COM-005).
- `feature_inventory_status` — the named dependencies are not an inventory, and the Catalyst TraceFlags warning is open (COM-002, P23-002).
- `instance_object_inventory_status` — 17 logins of unstated type, plus jobs, credentials and linked objects, are not inventoried (COM-002).
- `performance_baseline_status` and `peak_change_rate` — nothing was measured (COM-007).
- `rpo` and `rto` — stated by the business but not checked against the offline method; the one-hour Sunday window is unrehearsed (COM-008, P23-008).
- `authentication_model` MIXED_AUTH — the Advisor states the SQL login must move to managed identity under the Entra-only policy, but no typed remediation answer exists (COM-009).
- `application_cutover_owner` — not named (COM-009, COM-012).
- `validation_plan_status` and `rollback_plan_status` — not stated (COM-010, COM-011).
- Backup encryption and Always Encrypted — TDE is off, but these are not stated, so the COM-006 condition cannot be shown false.
- `dms_backup_landing_zone` — SMB share or Blob container not chosen; it decides whether the integration runtime applies (P23-005, P23-009).
- `blob_https_reachability` UNKNOWN — the upload path to Blob is untested and transfer speed is unmeasured (P23-004).
- P23-001 — the Advisor reports the target Managed Instance as not provisioned, but only in free text, so the row stays unknown until verified.

**🧾 Assumptions and inherited Advisor facts**

- Path resolved to P23: target `Azure SQL Managed Instance` with method `Azure DMS (offline)` matches only P23's alias. No disambiguation question was needed.
- Non-interactive run: no question was put to the user. Facts not inherited stay UNKNOWN and appear in the JSON `questionsAsked` with their UNKNOWN effect. Answering them could change the verdict.
- A row fed by several questions is confirmed only when every applicable answer satisfies it. Any unknown makes it unknown; any missing makes it missing.
- `tde_status` is known (TDE off), but COM-006 also needs backup-encryption and Always Encrypted inventory, which no question asks. COM-006 stays unknown.
- No row is confirmed. No verified evidence record was supplied, and the Advisor's self-reported flags (`dependenciesToolConfirmed` true, `performanceMeasured` false) confirm nothing.
- The KB states no version, edition or OS floor for P23 and no numeric Managed Instance database limit. The Advisor's "documented from SQL Server 2008" caveat is outside the KB and is not used.
- The Advisor's `controlPlane` `azure-migrate` is carried. No P23 prerequisite depends on it, and the assessment path P28 is not selected.
- No platform overlay applies. P27 is required only for an AVS-hosted SQL Server.
- Advisor versions (knowledge base and decision rules v3.15) are the Advisor's own lines. The prerequisite KB is v1.11; the schema line is 1.0.
- This plan asserts no Azure-side verification, no architect approval and no target selection.

Inherited from the Advisor (provisional, confidence low) — carried, not re-asked:

- `source_version` SQL2014 — carried; no KB floor for P23.
- `source_edition` EXPRESS — carried; Express as a DMS source is an open item.
- `source_os` WINDOWS_SERVER_2012_OR_LATER — carried; no KB OS floor.
- `source_location` ON_PREM — carried; matches the on-premises case in P23-005.
- `database_count` 2 — carried; no numeric KB limit.
- `target_region` Sweden Central — named only; availability unverified.
- `tier` General Purpose — indicated, not sized (not convertible).
- `size` UNDER_150_GB — band only (not convertible).
- `source_permissions` SYSADMIN_AVAILABLE — source sysadmin carried; target not stated.
- `downtime` OFFLINE — carried as `downtime_tolerance`; window fit unproven.
- `authentication` MIXED_AUTH — carried as mixed; remediation expected but not typed.
- `performance` null — not measured (not convertible).
- `feature_dependencies` — named, not an inventory (not convertible).
- `ancillary_services` NONE_CONFIRMED — not an inventory (not convertible).
- `rpo` — requirement only (not convertible).
- `rto` — requirement only (not convertible).
- `tde_status` TDE_NOT_ENABLED — carried; P23-007 not applicable.
- `recovery_model` SIMPLE — carried; not consumed by P23.
- `log_chain_status` CHAIN_BROKEN — converted to `backup_chain_status` MISSING; not consumed by P23.
- `blob_https_reachability` UNKNOWN — converted to `blob_https_status` UNKNOWN; staging route untested.
- `method` Azure DMS (offline) — exact P23 alias; `dms_migration_mode` not asked.
- `controlPlane` azure-migrate — carried; no P23 dependency.
- `targetAvailabilityDuringSync` not-present — carried; consistent with offline.
- `businessCutoverDowntime` total-migration-time — carried; outage starts at migration start (P23-008).

**➡️ Next actions**

1. Record the exact SQL Server build, edition and OS, and confirm whether Express is a supported DMS backup source (COM-001, P23-002). The bundled KB cannot settle this.
2. Provision the target Managed Instance with tier, vCores and subnet recorded (P23-001). Then capture the 7-day performance baseline and size the tier (COM-003, COM-007).
3. Grant the migration account Contributor on the instance and storage and Reader on the resource group, and export the role assignments (P23-003, COM-004).
4. Register `Microsoft.DataMigration` and show `Registered` (P23-006). Run the Blob HTTPS upload test at the largest database size and record transfer speed (P23-004).
5. Choose SMB share or Blob for backup staging. If SMB, install the dedicated integration runtime and prove TCP 443 and 445 (P23-005, P23-009).
6. Run the compatibility assessment to zero blocking findings, resolve the Catalyst TraceFlags warning, and complete the feature and instance-object inventory (P23-002, COM-002).
7. Inventory the logins by type and move the website SQL login to managed identity before cutover. Name the application cutover owner (COM-009, COM-012).
8. Agree RPO and RTO in writing. Rehearse the offline DMS run, timed from migration start against the one-hour window (COM-008, P23-008).
9. Confirm routing and DNS from the DMS runtime (COM-005). Write the validation (COM-010) and rollback (COM-011) plans, and confirm backup encryption and Always Encrypted status (COM-006).
10. Re-run this plan with the answers and verified evidence records. The verdict can move only when the unknowns are settled.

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
