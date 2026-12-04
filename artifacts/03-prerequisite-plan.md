> **Migration prerequisite plan — `Azure SQL Managed Instance — Modern DMS Offline`**
> **`blocked`** · `3` blocker(s) missing · `12` blocker(s) unknown · `1` blocker(s) reported
> Prerequisite KB **`v1.11`** · path **`P23`** · target **`Azure SQL Managed Instance`** · evaluated **`2026-12-04T10:21:56Z`**

Blocked: three blocking prerequisites are known unmet (the instance is still being created, its identity lacks Directory Readers, and the application still signs in with a SQL login the Entra-only instance will refuse) and twelve more blocking items have no evidence yet; the route itself is unchanged.

Prerequisite knowledge base v1.11 (bundled) · schema 1.0 · path catalog 1.0  
Handoff from `recommend-migration-path` (KB v3.15 · rules v3.15, evaluated 2026-12-04T10:20:00Z): Azure SQL Managed Instance — General Purpose via Azure DMS (offline) · `provisional` · confidence `low` · control plane `azure-migrate`  
*Non-interactive rehearsal: no question was put to the user. Each question the path would ask was answered from the brief, or recorded `UNKNOWN`.*

**🧩 Route**

| | |
| --- | --- |
| Method path | `P23` — Azure SQL Managed Instance — Modern DMS Offline (Microsoft-supported) |
| Target family | `Azure SQL Managed Instance` · tier General Purpose |
| Platform overlays | none — not an AVS-hosted target and no Data Box seed |
| Orchestration | Azure Catalyst migration wave (preview, per the handoff) driving Azure DMS offline; the catalog defines no control-plane overlay, so none is attached |
| Inherited, not re-asked | Azure DMS (offline) → `dms_migration_mode = OFFLINE`; offline tolerance (one hour on a Sunday); SQL Server 2014 SP3 Express on Windows Server 2019, on-premises; 2 databases; sysadmin available; mixed authentication; no TDE |

**📊 Readiness summary**

| Area | Confirmed | Reported | Missing | Unknown | Not applicable |
| --- | ---: | ---: | ---: | ---: | ---: |
| Common | 1 | 0 | 2 | 9 | 0 |
| P23 | 0 | 1 | 1 | 4 | 3 |
| **Total** | **1** | **1** | **3** | **13** | **3** |

Satisfied means ✅ confirmed (a typed fact feeds the row) or 🗣 reported (the requester's evidence list states it; no artefact was attached, so the skill cannot verify it and readiness is capped at `ready_with_conditions`). Pending means ❌ missing (known unmet) or ❓ unknown (not established); the evidence still expected is in the fifth column.

**📋 Prerequisites**

| Area | Prerequisite | Status | Blocking | Owner | Evidence required | Official source |
| --- | --- | --- | :---: | --- | --- | --- |
| Common | **COM-001** — Source version, build, edition, OS and location checked against the path floor | ✅ confirmed | yes | SQL platform owner | Sanitized inventory export and version/build query — Settled by the inherited typed facts. A stated fact, not an Azure-side check: keep the version/build query in the evidence index. | [SQL Server migration overview](https://learn.microsoft.com/en-us/data-migration/sql-server/overview) |
| Common | **COM-002** — Database-feature and instance-object inventory | ❓ unknown | yes | Database architect | Assessment export plus signed exception list — Still expected: the Azure Catalyst (Azure Migrate) Azure SQL assessment export with a signed exception list, plus an instance-object inventory covering the application's SQL login, server configuration and the absence of Agent jobs and linked servers. | [Create an Azure SQL assessment](https://learn.microsoft.com/en-us/azure/migrate/how-to-create-azure-sql-assessment) |
| Common | **COM-003** — Target region, tier, compute, storage, limits and capacity confirmed | ❓ unknown | yes | Azure/Fabric platform owner | Approved sizing record and quota/capacity evidence — Still expected: an approved sizing record for General Purpose 4 vCores against a baseline, the free-offer limits checked against the wave, and quota and capacity evidence once the instance is Ready. | [Azure SQL deployment options](https://learn.microsoft.com/en-us/azure/azure-sql/azure-sql-iaas-vs-paas-what-is-overview) |
| Common | **COM-004** — Least-privilege source and target roles assigned | ❌ missing | yes | Security owner | Sanitized role assignment and database permission export — Still expected: Directory Readers, or equivalent read access to Microsoft Entra ID, assigned to the instance identity, then a role-assignment export covering it and the migration identity. | [Azure RBAC best practices](https://learn.microsoft.com/en-us/azure/role-based-access-control/best-practices) |
| Common | **COM-005** — End-to-end routing, DNS and firewall validated from the migration runtime | ❓ unknown | yes | Network owner | Timestamped connectivity tests from each required hop — Still expected: timestamped tests from the instance to storage (a test restore once Ready), from the application host to the instance on 1433 and the redirect range, and name resolution of the instance and the storage private endpoint at each hop. | [Azure Architecture Framework — network security](https://learn.microsoft.com/en-us/azure/well-architected/security/networking) |
| Common | **COM-006** — Encryption and key inventory, custody and restore procedure | ❓ unknown | yes | Security and DBA owners | Certificate metadata, protected escrow reference and test-restore evidence; never include private keys — Still expected: a statement or backup header showing the backups are unencrypted, which makes this row not applicable, or the custody record of the backup certificate if they are encrypted. | [SQL Server encryption](https://learn.microsoft.com/en-us/sql/relational-databases/security/encryption/sql-server-encryption) |
| Common | **COM-007** — Performance baseline, throughput and change rate captured | ❓ unknown | yes | Performance owner | Query Store/DMV baseline and measured transfer test — Still expected: a Query Store/DMV baseline, the measured upload and restore times of the existing backups, and the peak change rate. | [Query Store best practices](https://learn.microsoft.com/en-us/sql/relational-databases/performance/best-practice-with-the-query-store) |
| Common | **COM-008** — Downtime, RPO, RTO, freeze window and go/no-go agreed | ❓ unknown | yes | Business and service owners | Approved cutover acceptance criteria — Still expected: signed acceptance criteria with RPO, RTO, the Sunday freeze window and who calls go or no-go. | [Reliability in the Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/reliability/) |
| Common | **COM-009** — Connection strings and owners inventoried; traffic switch defined | ❌ missing | yes | Application owner | Sanitized dependency map and owner-approved switch plan — Still expected: the application connecting with its managed identity, Entra users for it in both databases, the connection-string inventory and an owner-approved switch plan. | [Azure SQL connectivity troubleshooting](https://learn.microsoft.com/en-us/azure/azure-sql/database/troubleshoot-common-connectivity-issues) |
| Common | **COM-010** — Technical and business validation defined | ❓ unknown | yes | Test lead | Approved test plan, expected results and sign-off roles — Still expected: an approved plan covering row and object counts per database, checksums or samples, the cross-database view, the application's Entra sign-in and the sign-off roles. | [Monitor and tune SQL Server performance](https://learn.microsoft.com/en-us/sql/relational-databases/performance/monitor-and-tune-for-performance) |
| Common | **COM-011** — Rollback method, last reversible point and owner defined | ❓ unknown | yes | Migration lead | Rehearsed rollback runbook and signed decision matrix — Still expected: a rehearsed runbook whose fallback returns the application to the source with its SQL-login connection, because SQL Server 2014 cannot accept the Entra managed identity, plus the decision deadline and the source-retention period. | [SQL Server backup and restore](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/back-up-and-restore-of-sql-server-databases) |
| Common | **COM-012** — Every open item owned; evidence register kept | ❓ unknown | no | Migration PM | Action register and evidence index — Still expected: the action register with a named owner for each missing or unknown row, and this plan's evidence register kept current. | [Operational Excellence checklist](https://learn.microsoft.com/en-us/azure/well-architected/operational-excellence/checklist) |
| P23 | **P23-001** — Target instance provisioned before the migration activity | ❌ missing | yes | Azure migration engineer | `az sql mi show` returning `provisioningState: Succeeded`, with tier, vCore count and subnet recorded — Still expected: the provisioning state once creation finishes, with tier, vCores and subnet recorded. | [Create an Azure SQL Managed Instance](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/instance-create-quickstart) |
| P23 | **P23-002** — Compatibility assessment run, blocking findings resolved before the backup | ❓ unknown | yes | Database architect | Assessment report showing zero blocking findings; T-SQL scripts for instance-level objects verified as applied to the target — Still expected: the Azure Catalyst assessment report with zero blocking findings, and the scripts for the Entra login and users applied on the instance. | [SQL Server to Azure SQL Managed Instance migration overview](https://learn.microsoft.com/en-us/data-migration/sql-server/managed-instance/overview) |
| P23 | **P23-003** — Source sysadmin/CONTROL SERVER and Azure migration roles granted | ❓ unknown | yes | Security owner | `IS_SRVROLEMEMBER('sysadmin')` or `HAS_PERMS_BY_NAME(NULL, NULL, 'CONTROL SERVER')` returning 1; `az role assignment list` output for the migration identity — Still expected: the sysadmin check for the source login DMS uses, and the role-assignment export for the migration identity. | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-004** — Each backup in its own file in an SMB share or Blob container | 🗣 reported | yes | Storage owner | `RESTORE HEADERONLY` returning one backup set per file; share ACL or storage IAM export showing the service account with read and write — Stated by EV-001 (reported). To confirm: attach the RESTORE HEADERONLY output showing one backup set per file, and the storage IAM export. | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-005** — Self-hosted integration runtime for an SMB landing zone | ➖ not applicable | yes | Network owner | Runtime status showing Running in the DMS blade; firewall change record and `Test-NetConnection` results for TCP 443 and 445 — Not applicable on a Blob landing zone. | [Self-hosted integration runtime for SQL Server migrations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime) |
| P23 | **P23-006** — `Microsoft.DataMigration` resource provider registered | ❓ unknown | yes | Azure migration engineer | `az provider show -n Microsoft.DataMigration --query registrationState` returning `Registered` — Still expected: the registration state of Microsoft.DataMigration on the target subscription. | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-007** — TDE certificate migrated to the target first | ➖ not applicable | yes | Database architect | `SELECT name FROM sys.certificates` on the target confirming the certificate is present before the migration activity starts — Not applicable: no database uses TDE. | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-008** — Outage window sized from migration start | ❓ unknown | yes | Business owner | Signed change request recording migration start as outage start, with restore duration derived from a dry run against the target — Still expected: a dry-run restore of both databases on the instance, timed from migration start, and the signed change request. | [Supported database migration scenarios](https://learn.microsoft.com/en-us/azure/dms/resource-scenario-status) |
| P23 | **P23-009** — Self-hosted integration runtime auto-update | ➖ not applicable | no | Platform engineer | Runtime auto-update setting export showing auto-update enabled and its scheduled slot — Not applicable: no self-hosted integration runtime. | [Self-hosted integration runtime for database migrations — Recommendations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime#recommendations) |

**🚧 Blocking actions**

1. **COM-004** (❌ missing) — Least-privilege source and target roles assigned · Security owner — Still expected: Directory Readers, or equivalent read access to Microsoft Entra ID, assigned to the instance identity, then a role-assignment export covering it and the migration identity.
2. **COM-009** (❌ missing) — Connection strings and owners inventoried; traffic switch defined · Application owner — Still expected: the application connecting with its managed identity, Entra users for it in both databases, the connection-string inventory and an owner-approved switch plan.
3. **P23-001** (❌ missing) — Target instance provisioned before the migration activity · Azure migration engineer — Still expected: the provisioning state once creation finishes, with tier, vCores and subnet recorded.
4. **COM-002** (❓ unknown) — Database-feature and instance-object inventory · Database architect — Still expected: the Azure Catalyst (Azure Migrate) Azure SQL assessment export with a signed exception list, plus an instance-object inventory covering the application's SQL login, server configuration and the absence of Agent jobs and linked servers.
5. **COM-003** (❓ unknown) — Target region, tier, compute, storage, limits and capacity confirmed · Azure/Fabric platform owner — Still expected: an approved sizing record for General Purpose 4 vCores against a baseline, the free-offer limits checked against the wave, and quota and capacity evidence once the instance is Ready.
6. **COM-005** (❓ unknown) — End-to-end routing, DNS and firewall validated from the migration runtime · Network owner — Still expected: timestamped tests from the instance to storage (a test restore once Ready), from the application host to the instance on 1433 and the redirect range, and name resolution of the instance and the storage private endpoint at each hop.
7. **COM-006** (❓ unknown) — Encryption and key inventory, custody and restore procedure · Security and DBA owners — Still expected: a statement or backup header showing the backups are unencrypted, which makes this row not applicable, or the custody record of the backup certificate if they are encrypted.
8. **COM-007** (❓ unknown) — Performance baseline, throughput and change rate captured · Performance owner — Still expected: a Query Store/DMV baseline, the measured upload and restore times of the existing backups, and the peak change rate.
9. **COM-008** (❓ unknown) — Downtime, RPO, RTO, freeze window and go/no-go agreed · Business and service owners — Still expected: signed acceptance criteria with RPO, RTO, the Sunday freeze window and who calls go or no-go.
10. **COM-010** (❓ unknown) — Technical and business validation defined · Test lead — Still expected: an approved plan covering row and object counts per database, checksums or samples, the cross-database view, the application's Entra sign-in and the sign-off roles.
11. **COM-011** (❓ unknown) — Rollback method, last reversible point and owner defined · Migration lead — Still expected: a rehearsed runbook whose fallback returns the application to the source with its SQL-login connection, because SQL Server 2014 cannot accept the Entra managed identity, plus the decision deadline and the source-retention period.
12. **P23-002** (❓ unknown) — Compatibility assessment run, blocking findings resolved before the backup · Database architect — Still expected: the Azure Catalyst assessment report with zero blocking findings, and the scripts for the Entra login and users applied on the instance.
13. **P23-003** (❓ unknown) — Source sysadmin/CONTROL SERVER and Azure migration roles granted · Security owner — Still expected: the sysadmin check for the source login DMS uses, and the role-assignment export for the migration identity.
14. **P23-006** (❓ unknown) — `Microsoft.DataMigration` resource provider registered · Azure migration engineer — Still expected: the registration state of Microsoft.DataMigration on the target subscription.
15. **P23-008** (❓ unknown) — Outage window sized from migration start · Business owner — Still expected: a dry-run restore of both databases on the instance, timed from migration start, and the signed change request.

Reported, not confirmed: **P23-004** rests on the requester's statement (EV-001). It counts as satisfied but holds the plan at `ready_with_conditions` at best until its artefact is attached.

**❓ Remaining unknowns**

- COM-002 — no assessment export or instance-object inventory: a dependency nobody listed can still stop the restore or the cutover.
- COM-003 — sizing not approved and the region not named; the instance is not yet Ready.
- COM-005 — no hop-by-hop connectivity or name-resolution test from the instance or the application host.
- COM-006 — backup encryption not stated; it decides whether a certificate has to travel with the backups.
- COM-007 — no baseline, transfer timing or change rate, so neither vCores nor the window are evidenced.
- COM-008 — RPO, RTO, the freeze window and the go/no-go authority are not agreed.
- COM-010 — no approved validation plan, so nobody can say what 'migrated correctly' means on the Sunday.
- COM-011 — no rollback runbook; the fallback needs the SQL-login connection kept available.
- COM-012 — no named owners yet (non-blocking).
- P23-002 — no compatibility assessment, and the Entra principals for the application are not created.
- P23-003 — the Azure roles of the migration identity are not evidenced.
- P23-006 — the Microsoft.DataMigration registration is not evidenced.
- P23-008 — no signed change request and no dry-run restore timing.

**🧾 Assumptions and inherited Advisor facts**

- Non-interactive run: no question was put to the user. Each question the path would ask was answered from the rehearsal brief, or recorded UNKNOWN when the brief does not give it.
- The four items of the requester's evidence list are recorded as evidence records with status reported (EV-001 to EV-004). They state results of checks run on the demo environment with no artefact or hash attached, and the knowledge base forbids treating a free-text claim as verified evidence. A row they settle reads reported: satisfied on the requester's word, which caps readiness at ready_with_conditions.
- Rows settled by a reported record carry the basis reported_evidence:<id>. The output contract's basis list has no form for that case, so this one mirrors verified_evidence.
- Azure Catalyst is Azure Migrate under its new name, as the handoff states. The path catalog defines no control-plane overlay, so nothing is attached for it; its Azure SQL assessment is the evidence COM-002 and P23-002 expect, and a standalone P28 plan covers the discovery step if one is wanted. The wave orchestration is preview; P23 itself is a Microsoft-supported path.
- The largest database size, about 3 MB, comes from the brief, because the Advisor's size band does not convert into a number.
- The consumer input schema still describes the selected method candidate as having to be available, while the producer's current invariant 15 lets it read unknown_requires_assessment when only its prerequisite path holds it. The handoff follows the producer; settling P23 is what this plan is for.

Inherited from the Advisor (carried, never re-asked):

| Field | Value | Source | Note |
| --- | --- | --- | --- |
| `recommendation.target` | Azure SQL Managed Instance | `advisor` | Resolves with the method to P23; target family Azure SQL Managed Instance. |
| `recommendation.tier` | General Purpose | `advisor` |  |
| `recommendation.method` | Azure DMS (offline) | `advisor` | An alias of P23. P12 and P25 share it but name other targets, and P24 answers only to the online aliases, so the path resolves without a disambiguation question. |
| `recommendation.controlPlane` | azure-migrate | `advisor` | Azure Catalyst, Azure Migrate's new name, running a preview migration wave on Azure DMS. The path catalog defines no control-plane overlay, so nothing is attached for it. |
| `recommendation.targetAvailabilityDuringSync` | not-present | `advisor` |  |
| `recommendation.businessCutoverDowntime` | total-migration-time | `advisor` |  |
| `metadata.recommendationStatus` | provisional | `advisor` |  |
| `metadata.confidence` | low | `advisor` | Low upstream because the Blob path was unstated and the target depends on an unconfirmed authentication remediation. |
| `methodGateTrace.result` | unknown_requires_assessment | `advisor` | Held upstream by the blocking prerequisites of P23, which this plan evaluates. |
| `source_version` | SQL2014 | `advisor` |  |
| `source_edition` | EXPRESS | `advisor` |  |
| `source_os` | WINDOWS_SERVER_2012_OR_LATER | `advisor` |  |
| `source_location` | ON_PREM | `advisor` |  |
| `database_count` | 2 | `advisor` |  |
| `downtime_tolerance` | OFFLINE | `advisor` | Renamed from downtime; up to one hour on a Sunday. |
| `authentication_model` | MIXED_AUTH | `advisor` | Renamed from authentication. Against an Entra-only target it reads remediation_required for COM-009. |
| `tde_status` | TDE_NOT_ENABLED | `advisor` |  |
| `source_permissions` | SYSADMIN_AVAILABLE | `advisor` |  |
| `target_region` | EU region (exact region not stated) | `advisor` |  |
| `dms_migration_mode` | OFFLINE | `advisor` | Taken from the method alias Azure DMS (offline), not asked. |
| `recovery_model` | SIMPLE | `advisor` | Feeds P03-001 and P09-001 only; no P23 row consumes it. It is why the online variant P24 was refused upstream. |
| `backup_chain_status` | UNKNOWN | `advisor_converted` | From log_chain_status null through the crosswalk's otherwise branch; no P23 row consumes it. |
| `blob_https_status` | UNKNOWN | `advisor_converted` | From BLOB_HTTPS_UNKNOWN; no P23 row consumes it. The evidence list now reports the source-side upload (EV-001). |
| `mi_link_ports_status` | UNKNOWN | `advisor_converted` | From NOT_APPLICABLE through the otherwise branch; consumed by P08 only. |
| `largest_database_size_gb` | UNDER_150_GB | `advisor_not_convertible` | A band is not a number; asked again and answered from the brief: about 3 MB per database (0.003 GB). |
| `performance_baseline_status` | Light activity, small OLTP order application (qualitative; CPU, memory, IOPS and latency peaks not measured) | `advisor_not_convertible` | A qualitative statement is not a baseline; asked again, UNKNOWN. |
| `feature_inventory_status` | cross-DB queries | `advisor_not_convertible` | A recalled list is not an inventory; asked again, UNKNOWN. |
| `instance_object_inventory_status` | none (NONE_CONFIRMED) | `advisor_not_convertible` | A recalled 'none' is not a produced inventory; asked again, UNKNOWN. |
| `rpo` | UNKNOWN | `advisor_not_convertible` | Asked again; not given. |
| `rto` | UNKNOWN | `advisor_not_convertible` | Asked again; not given. |
| `blockers` | MI Link is impossible for this source: SQL Server 2014 is below the 2016 floor and Express is not an eligible edition. \| Online methods are impossible as the databases stand: both run in the SIMPLE recovery model, which refuses online DMS (P24-001) and the Log Replay Service (P09-001). \| Transactional replication into SQL MI is impossible: the publisher would be SQL Server 2014, below the 2016 floor. \| Azure SQL Database and SQL database in Fabric cannot host the workload as it stands: a view reads the other database through a three-part name. | `advisor` | Carried as context. None of them concerns P23. |

Answers used for the questions the path still needed (non-interactive):

| Question | Answer | Feeds | From |
| --- | --- | --- | --- |
| `largest_database_size_gb` | `within_capacity` | COM-003 | about 3 MB per database (0.003 GB), from the brief |
| `target_tier` | `unknown` | COM-003 | General Purpose, 4 vCores, free offer (EV-002); not sized against a baseline |
| `target_permissions` | `insufficient` | COM-004 | Directory Readers not yet assigned to the instance identity (EV-004) |
| `rpo` | `unknown` | COM-008 | not given |
| `rto` | `unknown` | COM-008 | not given |
| `peak_change_rate` | `unknown` | COM-007 | not given |
| `performance_baseline_status` | `UNKNOWN` | COM-007 | no baseline in the evidence list |
| `feature_inventory_status` | `UNKNOWN` | COM-002 | no assessment export |
| `instance_object_inventory_status` | `UNKNOWN` | COM-002 | no inventory |
| `network_path_status` | `UNKNOWN` | COM-005 | configuration stated, no hop-by-hop test (EV-001, EV-003) |
| `dns_status` | `UNKNOWN` | COM-005 | private DNS zone linked, no resolution test (EV-003) |
| `validation_plan_status` | `UNKNOWN` | COM-010 | no approved plan |
| `rollback_plan_status` | `UNKNOWN` | COM-011 | no runbook |
| `application_cutover_owner` | `unknown` | COM-009, COM-012 | not named |
| `dms_backup_landing_zone` | `AZURE_BLOB_STORAGE` | P23-005 | backups in Azure Blob Storage (EV-001) |

Evidence register (all `reported`: stated in the brief, no artefact or hash attached):

| ID | Type | Status | Statement | Supports |
| --- | --- | --- | --- | --- |
| EV-001 | backup_set_and_upload | reported | Full backups WITH CHECKSUM, verified with RESTORE VERIFYONLY, uploaded over HTTPS to Azure Blob Storage through a private endpoint with a Microsoft Entra token (no SAS, no account key; shared key access disabled), one folder per database. | P23-004, COM-005 |
| EV-002 | target_instance_configuration | reported | Target SQL MI: General Purpose, 4 vCores, free offer, same region as the storage, no public endpoint, Microsoft Entra-only authentication with an Entra admin set; still being created, not yet Ready. | P23-001, COM-003, COM-004, COM-005 |
| EV-003 | network_and_identity_configuration | reported | Instance system-assigned identity holds Storage Blob Data Reader on the storage account; storage private DNS zone linked to the instance network; source network peered to the instance network; NSG allows 1433 and 11000-11999 from the virtual network. | COM-004, COM-005 |
| EV-004 | open_items_statement | reported | Not done yet: Directory Readers for the instance identity, Entra login and users for the website's managed identity, database restore, post-migration validation, application moved from its SQL login to the managed identity. | COM-004, COM-009, COM-010, P23-002, P23-008 |

**➡️ Next actions**

1. Let the instance finish provisioning, then record its provisioning state, tier, vCores and subnet (P23-001, Azure migration engineer).
2. Assign Directory Readers, or equivalent read access to Microsoft Entra ID, to the instance's system-assigned identity, and export the role assignments together with the migration identity's Contributor and Reader scopes (COM-004, P23-003, Security owner).
3. Move the application's connection from its SQL login to its managed identity, create the Entra login and users in both databases, and get the switch plan approved (COM-009, P23-002, Application owner).
4. Run the Azure Catalyst Azure SQL assessment and keep the export with the instance-object inventory; retake the backups if it changes anything on the source (COM-002, P23-002, Database architect).
5. Register the Microsoft.DataMigration resource provider (P23-006, Azure migration engineer).
6. Run timestamped connectivity tests: instance to storage through a test restore once Ready, application host to the instance, and name resolution at each hop (COM-005, Network owner).
7. Attach the RESTORE HEADERONLY output and the storage IAM export so P23-004 moves from reported to confirmed (Storage owner).
8. Rehearse the offline wave on the instance, time it from migration start, and get the change request signed with RPO, RTO, the freeze window and the go/no-go authority (P23-008, COM-008, Business owner).
9. Write and approve the validation plan, covering counts, checksums, the cross-database view and the application's Entra sign-in, and the rollback runbook back to the source with its SQL-login connection (COM-010, COM-011).
10. Capture the performance baseline and transfer timings (COM-007), state whether the backups are encrypted (COM-006), and name an owner for every open row (COM-012).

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

---

The machine-readable form of this plan is `03-prerequisite-plan.json` (conforms to the skill's `output.schema.json`). It reports readiness only: it selects no other target or method, provisions nothing, executes nothing and claims no architect approval.
