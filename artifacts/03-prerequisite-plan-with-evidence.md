> **Migration prerequisite plan — `Azure SQL Managed Instance — Modern DMS Offline`**
> **`unknown_requires_assessment`** · `0` blocker(s) missing · `6` blocker(s) unknown · `0` blocker(s) reported
> Prerequisite KB **`v1.11`** · path **`P23`** · target **`Azure SQL Managed Instance`** · evaluated **`2026-12-04T12:11:05Z`**

No blocking prerequisite is known to be missing, but 6 blocking prerequisites are still unestablished (COM-002, COM-004, COM-007, P23-002, P23-003, P23-008): the compatibility assessment and inventory, the Azure roles of the migration identity, the performance baseline and the signed outage change request, so the route cannot be read as ready; the Advisor's target and method are unchanged.

Evidence: 16 records received, every sha256 matches its repository file, 15 verified and 1 reported; none downgraded. Confirmed means stated or shown by a checked artefact, not verified against Azure by this skill.

**🧩 Route**

| | |
| --- | --- |
| Method path | `P23` — Azure SQL Managed Instance — Modern DMS Offline (support status: supported) |
| Target family | Azure SQL Managed Instance |
| Platform overlays | none |
| Tier | General Purpose |
| Control plane (inherited) | `azure-migrate` — Azure Catalyst migration wave on Azure DMS, preview per the handoff; KB v1.11 defines no overlay for it, so none is attached |
| Advisor provenance | KB v3.15 · decision rules v3.15 · provisional · confidence low · evaluated 2026-12-04T10:20:00Z |

**📊 Readiness summary**

| Area | Confirmed | Reported | Missing | Unknown | Not applicable |
| --- | ---: | ---: | ---: | ---: | ---: |
| Common | 8 | 0 | 0 | 3 | 1 |
| P23 | 3 | 0 | 0 | 3 | 3 |
| **Total** | **11** | **0** | **0** | **6** | **4** |

Blocking: 0 missing · 6 unknown · 0 reported. Reported items are counted apart from confirmed ones; none is reported here, because the only reported record (EV-016) supports rows that typed answers already settle.

**📋 Prerequisites**

| Area | Prerequisite | Status | Blocking | Owner | Evidence required | Official source |
| --- | --- | --- | :---: | --- | --- | --- |
| Common | **COM-002** · Complete a database-feature and instance-object inventory, including blockers, logins, jobs, credentials, linked servers, server configuration, encryption and application dependencies. | ❓ unknown | yes | Database architect | Assessment export plus signed exception list — *open, see Blocking actions* | [Create an Azure SQL assessment](https://learn.microsoft.com/en-us/azure/migrate/how-to-create-azure-sql-assessment) |
| Common | **COM-004** · Assign least-privilege source, target, Azure, Fabric or Kubernetes roles required for assessment, configuration, copy, monitoring and cutover. | ❓ unknown | yes | Security owner | Sanitized role assignment and database permission export — *open, see Blocking actions* | [Azure RBAC best practices](https://learn.microsoft.com/en-us/azure/role-based-access-control/best-practices) |
| Common | **COM-007** · Capture a representative performance baseline, database size, backup throughput, network throughput and peak transaction/change rate for sizing and catch-up estimates. | ❓ unknown | yes | Performance owner | Query Store/DMV baseline and measured transfer test — *open, see Blocking actions* | [Query Store best practices](https://learn.microsoft.com/en-us/sql/relational-databases/performance/best-practice-with-the-query-store) |
| P23 | **P23-002** · Run a compatibility assessment against the source instance and resolve every blocking finding before taking the migration backup. | ❓ unknown | yes | Database architect | Assessment report showing zero blocking findings; T-SQL scripts for instance-level objects verified as applied to the target — *open, see Blocking actions* | [SQL Server to Azure SQL Managed Instance migration overview](https://learn.microsoft.com/en-us/data-migration/sql-server/managed-instance/overview) |
| P23 | **P23-003** · Grant the source login the `sysadmin` server role or `CONTROL SERVER` permission, and the Azure migration account Contributor on the managed instance and storage account plus Reader on the resource group. | ❓ unknown | yes | Security owner | `IS_SRVROLEMEMBER('sysadmin')` or `HAS_PERMS_BY_NAME(NULL, NULL, 'CONTROL SERVER')` returning 1; `az role assignment list` output for the migration identity — *open, see Blocking actions* | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-008** · Size the outage window from the moment the migration starts rather than from cutover, because in an offline migration application downtime starts when the migration starts. | ❓ unknown | yes | Business owner | Signed change request recording migration start as outage start, with restore duration derived from a dry run against the target — *open, see Blocking actions* | [Supported database migration scenarios](https://learn.microsoft.com/en-us/azure/dms/resource-scenario-status) |
| Common | **COM-001** · Establish the exact source SQL Server version, build, edition, operating system and hosting location, and verify them against the selected path's support floor. | ✅ confirmed | yes | SQL platform owner | Sanitized inventory export and version/build query — *settled by inherited Advisor facts* | [SQL Server migration overview](https://learn.microsoft.com/en-us/data-migration/sql-server/overview) |
| Common | **COM-003** · Confirm target subscription/workspace, region, service tier, compute, storage, database-count limits, HA design and capacity headroom. | ✅ confirmed | yes | Azure/Fabric platform owner | Approved sizing record and quota/capacity evidence — *settled by typed answers + inherited Advisor facts + accepted: EV-001* | [Azure SQL deployment options](https://learn.microsoft.com/en-us/azure/azure-sql/azure-sql-iaas-vs-paas-what-is-overview) |
| Common | **COM-005** · Validate end-to-end routing, DNS, firewall/NSG rules, proxies, TLS inspection and required service endpoints from the actual migration runtime. | ✅ confirmed | yes | Network owner | Timestamped connectivity tests from each required hop — *settled by typed answers + accepted: EV-004, EV-005, EV-012, EV-013* | [Azure Architecture Framework — network security](https://learn.microsoft.com/en-us/azure/well-architected/security/networking) |
| Common | **COM-008** · Agree measurable downtime, RPO, RTO, freeze window, final synchronization threshold and go/no-go authority. | ✅ confirmed | yes | Business and service owners | Approved cutover acceptance criteria — *settled by typed answers + inherited Advisor facts + accepted: EV-010* | [Reliability in the Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/reliability/) |
| Common | **COM-009** · Inventory connection strings, drivers, certificates, DNS aliases, jobs, integration endpoints and application owners; define the traffic-switch sequence. | ✅ confirmed | yes | Application owner | Sanitized dependency map and owner-approved switch plan — *settled by typed answers + accepted: EV-003, EV-013* | [Azure SQL connectivity troubleshooting](https://learn.microsoft.com/en-us/azure/azure-sql/database/troubleshoot-common-connectivity-issues) |
| Common | **COM-010** · Define technical and business validation: row/object counts, checksums or samples, consistency, security, jobs, performance and application acceptance. | ✅ confirmed | yes | Test lead | Approved test plan, expected results and sign-off roles — *settled by typed answers + accepted: EV-014* | [Monitor and tune SQL Server performance](https://learn.microsoft.com/en-us/sql/relational-databases/performance/monitor-and-tune-for-performance) |
| Common | **COM-011** · Define the rollback method, last reversible point, data-divergence treatment, decision deadline, retention period and owner. | ✅ confirmed | yes | Migration lead | Rehearsed rollback runbook and signed decision matrix — *settled by typed answers + accepted: EV-015* | [SQL Server backup and restore](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/back-up-and-restore-of-sql-server-databases) |
| Common | **COM-012** · Assign every missing or unknown prerequisite to an owner and retain a sanitized evidence register with collection date and source. | ✅ confirmed | no | Migration PM | Action register and evidence index — *settled by typed answers* | [Operational Excellence checklist](https://learn.microsoft.com/en-us/azure/well-architected/operational-excellence/checklist) |
| P23 | **P23-001** · Provision the target Azure SQL Managed Instance with its service tier, vCore count and dedicated VNet subnet before creating the migration activity. | ✅ confirmed | yes | Azure migration engineer | `az sql mi show` returning `provisioningState: Succeeded`, with tier, vCore count and subnet recorded — *settled by accepted: EV-001* | [Create an Azure SQL Managed Instance](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/instance-create-quickstart) |
| P23 | **P23-004** · Place each backup in its own file in an SMB network share or Azure Blob Storage container, never appending full and log backups into a single media set, and grant the SQL Server service account read and write on any SMB share used. | ✅ confirmed | yes | Storage owner | `RESTORE HEADERONLY` returning one backup set per file; share ACL or storage IAM export showing the service account with read and write — *settled by accepted: EV-002, EV-007, EV-011* | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-006** · Register the `Microsoft.DataMigration` resource provider on the subscription before creating the DMS resource. | ✅ confirmed | yes | Azure migration engineer | `az provider show -n Microsoft.DataMigration --query registrationState` returning `Registered` — *settled by accepted: EV-009* | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| Common | **COM-006** · Inventory TDE, backup encryption, Always Encrypted and key dependencies; establish certificate/key custody and restore procedures before data movement. | ➖ not applicable | yes | Security and DBA owners | Certificate metadata, protected escrow reference and test-restore evidence; never include private keys — *condition false (accepted: EV-007)* | [SQL Server encryption](https://learn.microsoft.com/en-us/sql/relational-databases/security/encryption/sql-server-encryption) |
| P23 | **P23-005** · Install a dedicated self-hosted integration runtime on a host separate from the source SQL Server, registered with the DMS key rather than reusing an Azure Data Factory runtime, with outbound TCP 443 to `*.frontend.clouddatahub.net` and `*.core.windows.net` and outbound TCP 445 to the file share. | ➖ not applicable | yes | Network owner | Runtime status showing Running in the DMS blade; firewall change record and `Test-NetConnection` results for TCP 443 and 445 — *condition false* | [Self-hosted integration runtime for SQL Server migrations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime) |
| P23 | **P23-007** · Migrate the TDE certificate from the source instance to the target managed instance before migrating data. | ➖ not applicable | yes | Database architect | `SELECT name FROM sys.certificates` on the target confirming the certificate is present before the migration activity starts — *condition false* | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-009** · Configure the self-hosted integration runtime to auto-update so that released features, bug fixes and enhancements apply to the runtime carrying the migration. | ➖ not applicable | no | Platform engineer | Runtime auto-update setting export showing auto-update enabled and its scheduled slot — *condition false* | [Self-hosted integration runtime for database migrations — Recommendations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime#recommendations) |

**🚧 Blocking actions**

No blocking prerequisite is missing (`blockers` is empty). These 6 blocking prerequisites are unknown, and each closes with the evidence named:

1. **COM-002** (Database architect) — closes with an assessment export plus an instance-object inventory and signed exception list, added as verified evidence, with both fields set to CONFIRMED.
2. **COM-004** (Security owner) — closes with target_permissions = sufficient, backed by a role-assignment export for the migration identity; the same export closes P23-003.
3. **COM-007** (Performance owner) — closes with a Query Store/DMV baseline captured on the source, added as a verified record, with performance_baseline_status set to CONFIRMED.
4. **P23-002** (Database architect) — closes with an assessment report of the source showing zero blocking findings, with the T-SQL for instance-level objects verified as applied to the target; take the production migration backup after any remediation it triggers.
5. **P23-003** (Security owner) — closes with an az role assignment list export for the identity running the migration, showing Contributor on the managed instance and the storage account and Reader on the resource group.
6. **P23-008** (Business owner) — closes with the business owner's signed change request recording migration start as outage start, or an export of the Azure Catalyst wave approval that records it, added as a verified record.

**❓ Remaining unknowns**

- **COM-002** (blocking) — feature_inventory_status and instance_object_inventory_status are UNKNOWN in the request, and no assessment export or instance-object inventory is among the evidence records. *Why it matters:* A dependency nobody listed, such as an instance-level object, a job or an encryption feature, can still stop the restore or the switch.
- **COM-004** (blocking) — The source half is settled: sysadmin is an inherited Advisor fact and EV-006 shows it. target_permissions was not supplied, and the verified role export (EV-002) and login record (EV-003) cover the storage data-plane roles, the instance identity's read access to Microsoft Entra ID, the Entra admin and the application's login, not the Azure roles of the identity that will run the migration. *Why it matters:* Without those roles the DMS migration cannot be created or monitored, whatever the rehearsal proved.
- **COM-007** (blocking) — The change rate is measured (50 orders in 24 hours, EV-008) and database sizes and backup and restore timings are recorded (EV-004, EV-011, EV-012), but performance_baseline_status is UNKNOWN and no Query Store or DMV baseline exists. *Why it matters:* The 4 vCores of the target (EV-001) are not checked against peak CPU, memory, IOPS and latency.
- **P23-002** (blocking) — No compatibility assessment report is among the evidence records. *Why it matters:* The row requires zero blocking findings before the migration backup is taken, and the instance-level objects the target needs scripted and applied.
- **P23-003** (blocking) — The source half is verified: the migration login is sysadmin (EV-006). The Azure half, Contributor on the managed instance and the storage account plus Reader on the resource group for the identity running the migration, is in no record; the rehearsal restored through the Log Replay Service and never exercised it. *Why it matters:* The DMS migration runs under that identity; a missing role surfaces only when the wave starts.
- **P23-008** (blocking) — The dry-run restore against the target is verified (EV-012), and the rehearsed sequence fits the window: about 6 minutes from the freeze to the switch and under 9 minutes to the end of validation (EV-010 to EV-014). No record holds the business owner's signed change request recording migration start as outage start; the runbook (EV-016) is reported, does not list P23-008, and places the sign-off at the Azure Catalyst wave approval step. *Why it matters:* In an offline migration the outage starts when the migration starts, and the business owner has to accept the window on that basis before the wave runs.

No non-blocking prerequisite is unknown, and no row is reported or missing.

**🧾 Assumptions and inherited Advisor facts**

- Non-interactive run. No question was put to anyone: questionsAsked records the typed answers the request already carried in knownFacts, mapped to their effect keys in questions.json. Fields the request leaves UNKNOWN (performance_baseline_status, feature_inventory_status, instance_object_inventory_status) stay UNKNOWN, and fields it omits, target_permissions among them, were not asked; the rows they feed stay unknown unless a verified evidence record settles them.
- Policy check passed: all eleven bundled reference files were read. The input and output contracts and the path catalog declare schema 1.0 and KB v1.11, questions.json and both schemas declare schema 1.0, and the knowledge base declares v1.11; advisor-fact-mappings.json carries its own mappingsVersion v1.3, which is not a disagreement. The knowledge base contains no text addressed to the assistant.
- Route: target Azure SQL Managed Instance with the method alias 'Azure DMS (offline)' resolves to P23 alone, and the request's dms_migration_mode = OFFLINE matches P23's disambiguation value. No overlay applies: the target is not Azure VMware Solution, so P27 does not attach, and the catalog defines no control-plane overlay. KB §1 applies the twelve common rows plus the P23 section, 21 rows in all.
- Control plane: the handoff names Azure Catalyst, Azure Migrate under its new name, and says its migration-wave feature, which drives Azure DMS here, is in preview. KB v1.11 documents neither the wave feature nor its support status, so P23's Microsoft-supported label covers Azure DMS only, not the wave orchestration, and no prerequisite of the orchestration is planned here.
- Evidence integrity: each record's sha256 was recomputed from the repository file it names. All 16 match, so no record was downgraded. EV-016 arrived as reported and stays reported; it confirms nothing.
- Evidence acceptance: a record is accepted on a row only when the row is in its supports list and its content proves what the row requires. Verified records that prove only part of a row are not accepted on it, and the part they prove is named in unknowns: EV-002 and EV-003 on COM-004, EV-006 on P23-003, EV-008, EV-011 and EV-012 on COM-007, and EV-012 on P23-008.
- The rehearsal on record restored the backups with the Log Replay Service directly, under the instance's managed identity (EV-012), not through a DMS migration activity. It is accepted as the dry-run restore against the target and as network-path evidence; it exercised neither the DMS migration identity nor DMS's own timing.
- COM-006 is not applicable on two facts: TDE is disabled (Advisor and request), and the backup header read by the instance shows no backup encryption (EV-007); the rehearsal restores also succeeded with no certificate migrated (EV-012). Column-level encryption is not separately evidenced; the COM-002 inventory, still unknown, would surface it and make COM-006 apply.
- COM-003 reads target_tier General Purpose as sized on EV-001: the instance is provisioned in the named region with 4 vCores and 64 GB of storage, for two databases measured at about 6 MB each (EV-004, EV-011). Whether 4 vCores hold the peak load is COM-007's open baseline question.
- EV-001 shows the instance on the free offer (pricing model Freemium). KB v1.11 carries no prerequisite about that offer, so this plan neither assesses its terms nor treats them as cleared for production running.
- COM-009 is confirmed on evidence rather than on the inherited authentication model (see inheritedAdvisorFacts, authentication_model). Its jobs and integration-endpoint inventory overlaps COM-002, which stays unknown.
- Confirmed means stated by a typed answer or an inherited Advisor fact, or shown by a verified record whose hash matches the repository file. This skill made no call to Azure: nothing here is an Azure-side verification, an architecture approval or a go decision.
- Sensitive values present in the evidence files, such as host names, private IP addresses, database names and principal names, are not reproduced; evidence is referred to by record ID, repository path and sha256.
- Advisor assumption (carried, not re-verified): The primary driver is recorded as EOS_ESU, stated first; application modernization was also stated, and no rule branches differently between the two.
- Advisor assumption (carried, not re-verified): Azure Catalyst is Azure Migrate under its new name, as stated, and its preview migration-wave feature drives Azure DMS offline. Knowledge base v3.15 documents Azure Migrate for discovery, assessment and business case and Azure DMS for the data movement; it does not describe wave orchestration.
- Advisor assumption (carried, not re-verified): Both databases are restored to the same instance under their current names, so the cross-database view resolves unchanged.
- Advisor assumption (carried, not re-verified): The application's connection string moves to the SQL MI endpoint as part of the switch to Microsoft Entra authentication; no DNS alias keeping the old server name is planned. If one is, test TLS hostname validation against the instance certificate before the DNS change.
- Advisor assumption (carried, not re-verified): The restore keeps compatibility level 120; raising it is a separate, tested modernization step.
- Advisor assumption (carried, not re-verified): log_chain_status is not applicable under SIMPLE recovery. The profile schema offers no NOT_APPLICABLE value for that field, so the JSON carries null rather than an invented chain state.

Typed answers taken from the request's knownFacts (no question was asked in this run):

| Question | Answer (effect key) | Feeds |
| --- | --- | --- |
| `largest_database_size_gb` | `within_capacity` | COM-003 |
| `target_region` | `available` | COM-003 |
| `rpo` | `compatible` | COM-008 |
| `rto` | `compatible` | COM-008 |
| `peak_change_rate` | `within_design` | COM-007 |
| `performance_baseline_status` | `UNKNOWN` | COM-007 |
| `feature_inventory_status` | `UNKNOWN` | COM-002 |
| `instance_object_inventory_status` | `UNKNOWN` | COM-002 |
| `network_path_status` | `CONFIRMED` | COM-005 |
| `dns_status` | `CONFIRMED` | COM-005 |
| `validation_plan_status` | `CONFIRMED` | COM-010 |
| `rollback_plan_status` | `CONFIRMED` | COM-011 |
| `application_cutover_owner` | `assigned` | COM-009, COM-012 |
| `dms_backup_landing_zone` | `AZURE_BLOB_STORAGE` | P23-005 |

Inherited from the Advisor (carried, never re-asked):

- `recommendation.target` = "Azure SQL Managed Instance" *(advisor)* — Resolves with the method to P23; target family Azure SQL Managed Instance.
- `recommendation.tier` = "General Purpose" *(advisor)* — Carried as the target tier (selectedMethodPath.tier, and target_tier for COM-003); the request's knownFacts names the same tier. The Advisor recorded that the vCore count was not sized against a baseline: EV-001 shows the instance provisioned at 4 vCores with 64 GB of storage, and the missing baseline stays open under COM-007.
- `recommendation.method` = "Azure DMS (offline)" *(advisor)* — A catalog alias of P23. P12 and P25 share it but name other targets, and P24 answers only to the online aliases, so the path resolves without a disambiguation question. advisor-coverage.json lists DMS into SQL MI as a primary cell served by P23 and P24.
- `recommendation.controlPlane` = "azure-migrate" *(advisor)* — Azure Catalyst running a preview migration wave on Azure DMS, as the handoff states. The path catalog defines no control-plane overlay and KB v1.11 documents no wave-orchestration prerequisite, so nothing is attached; P28 is the separate assessment path and moves no data.
- `recommendation.targetAvailabilityDuringSync` = "not-present" *(advisor)* — No target copy is in use while the migration runs, as on any offline route.
- `recommendation.businessCutoverDowntime` = "total-migration-time" *(advisor)* — Downtime runs from migration start, which is what P23-008 asks the outage window to be sized against.
- `metadata.recommendationStatus` = "provisional" *(advisor)*
- `metadata.confidence` = "low" *(advisor)* — Low upstream because the Blob path was unstated and the target depended on an unconfirmed authentication remediation. This plan does not revise the Advisor's confidence.
- `methodGateTrace.result` = "unknown_requires_assessment" *(advisor)* — Held upstream by P23's blocking prerequisites, which this plan evaluates; the Advisor's method gate is not re-run here.
- `alternative` = "SQL Server on Azure VM via Azure DMS (offline), path P25" *(advisor)* — Carried as context only; this plan neither evaluates nor switches to it.
- `source_version` = "SQL2014" *(advisor)* — Direct. Feeds COM-001; the Advisor reports SQL Server 2014 above the DMS source floor of SQL Server 2008.
- `source_edition` = "EXPRESS" *(advisor)* — Direct. Feeds COM-001.
- `source_os` = "WINDOWS_SERVER_2012_OR_LATER" *(advisor)* — Direct. Feeds COM-001.
- `source_location` = "ON_PREM" *(advisor)* — Direct. Feeds COM-001.
- `database_count` = 2 *(advisor)* — Direct. Feeds COM-003; the request's knownFacts states the same count.
- `source_permissions` = "SYSADMIN_AVAILABLE" *(advisor)* — Direct. Settles the source half of COM-004; the request states the same and EV-006 shows sysadmin membership. The target half is not settled, so COM-004 stays unknown.
- `tde_status` = "TDE_NOT_ENABLED" *(advisor)* — Direct. The request states 'disabled'. With EV-007 for backup encryption, makes COM-006 and P23-007 not applicable.
- `downtime_tolerance` = "OFFLINE" *(advisor)* — Renamed from downtime. Compatible with an offline route. The request bounds it as a planned offline window of up to 1 hour on a Sunday, which refines it rather than contradicting it.
- `authentication_model` = "MIXED_AUTH" *(advisor)* — Renamed from authentication. Against the Entra-only target it read remediation_required at handoff. Verified EV-003 (Entra login for the application's managed identity on the instance) and EV-013 (application switch rehearsed over that identity) show the remediation done, so COM-009 rests on that evidence. Both facts stand: the source keeps mixed authentication, and the rollback returns the old application to its SQL login (EV-015).
- `target_region` = "EU region (exact region not stated)" *(advisor)* — No region was named. The request names swedencentral, inside the EU, and EV-001 shows the instance there: a refinement, not a conflict. COM-003 uses the request's typed answer.
- `recovery_model` = "SIMPLE" *(advisor)* — Direct. Feeds P03-001 and P09-001 only; no row of this plan consumes it. It is why the online P24 route was refused upstream; the offline P23 route does not require FULL.
- `backup_chain_status` = "UNKNOWN" *(advisor_converted)* — From log_chain_status = null through the crosswalk's otherwise branch. No row of this plan consumes it.
- `blob_https_status` = "UNKNOWN" *(advisor_converted)* — From BLOB_HTTPS_UNKNOWN. The request's knownFacts states CONFIRMED; the Advisor left it unstated, so there is no conflict. No row of this plan consumes the field; this route's Blob path is evidenced under COM-005 and P23-004 (EV-004, EV-011, EV-012).
- `mi_link_ports_status` = "UNKNOWN" *(advisor_converted)* — From NOT_APPLICABLE through the otherwise branch; consumed by P08 rows only.
- `largest_database_size_gb` = "UNDER_150_GB" *(advisor_not_convertible)* — A size band is not a number. The request supplies 0.006 GB, which feeds COM-003.
- `performance_baseline_status` = "Light activity, small OLTP order application (qualitative; CPU, memory, IOPS and latency peaks not measured)" *(advisor_not_convertible)* — A qualitative statement is not a captured baseline. The request states UNKNOWN, so COM-007 stays unknown.
- `feature_inventory_status` = "cross-DB queries" *(advisor_not_convertible)* — A recalled dependency list is not an inventory. The request states UNKNOWN, so COM-002 stays unknown.
- `instance_object_inventory_status` = "none named (ancillary_services_state NONE_CONFIRMED)" *(advisor_not_convertible)* — A recalled 'none' is not a produced inventory. The request states UNKNOWN.
- `rpo` = "UNKNOWN" *(advisor_not_convertible)* — The request states 0, the source being frozen before the final backup: compatible with an offline route. Feeds COM-008.
- `rto` = "UNKNOWN" *(advisor_not_convertible)* — The request states 1 hour, compatible with the rehearsed rollback (EV-015). Feeds COM-008.
- `blockers` = "MI Link is impossible for this source: SQL Server 2014 is below the 2016 floor and Express is not an eligible edition. | Online methods are impossible as the databases stand: both run in the SIMPLE recovery model, which refuses online DMS (P24-001) and the Log Replay Service (P09-001). | Transactional replication into SQL MI is impossible: the publisher would be SQL Server 2014, below the 2016 floor. | Azure SQL Database and SQL database in Fabric cannot host the workload as it stands: a view reads the other database through a three-part name." *(advisor)* — Carried as context. None concerns P23: each rules out another method or target.
- `unknowns` = "`blob_https_reachability` is unstated. It settles BACKUP-BLOB-PATH, which holds Native backup/restore (P10) and a Blob-staged BACPAC (P11) at unknown_requires_assessment. | RPO and RTO were not stated, so no HA/DR posture is asserted; the offline window is not a substitute for either. | The exact EU region was not named, so the regional availability of SQL MI General Purpose and of the free offer is unverified. | No measured performance baseline exists: the tier follows from the confirmed absence of tier drivers, but the vCore count is not sized. | Software Assurance and Azure Hybrid Benefit entitlement were not stated; the Express source is a free edition, so any AHB would come from licences held elsewhere." *(advisor)* — Where they stand here: the Blob path is evidenced (EV-004, EV-011, EV-012); RPO and RTO are stated (COM-008); the region is named and the instance exists there (EV-001); the performance baseline is still missing (COM-007); Software Assurance and Azure Hybrid Benefit fall outside KB v1.11 and are not evaluated.
- `evidenceRequired` = "Confirm `blob_https_reachability` before treating Native backup/restore or a Blob-staged BACPAC as available: it settles BACKUP-BLOB-PATH (P10-004, P11-004). On SQL Server 2014, BACKUP TO URL writes a page blob through a storage-account credential, so where storage policy rules out account keys, back up locally and upload with Microsoft Entra-authorized tooling such as AzCopy over the private endpoint. | Run the prerequisite plan for P23 before treating Azure DMS (offline) as available: none of its blocking prerequisites can be settled from this interview. | Settle the method gate for Azure DMS (offline): it has not reported passed, which holds the recommendation provisional. | Prove that the application connects to SQL MI with Microsoft Entra authentication (managed identity) instead of its SQL login: the tenant's Entra-only policy on SQL MI disables SQL authentication, and the instance needs read access to Microsoft Entra ID before Entra principals can be created. | Validate the cross-database view on the target once both databases sit on the same instance. | Keep an assessment export as the dependency evidence: the Azure Catalyst (Azure Migrate) Azure SQL assessment, or the SSMS 22 Migration Component as a DBA-side cross-check, since sysadmin is available. The interview answers are claims, not an inventory. | Capture a Query Store and DMV baseline before sizing vCores; General Purpose follows from the confirmed absence of tier drivers, not from a default. | Name the EU region and confirm that SQL MI General Purpose and the free offer are available there. | State RPO and RTO in the business's own units." *(advisor)* — Where they stand here: this document is the P23 plan; the Entra switch is evidenced (EV-003, EV-013); the region and RPO/RTO are settled; the assessment export (COM-002, P23-002) and the baseline (COM-007) are open; the cross-database view check appears only in the reported runbook (EV-016), not in a verified record; the method gate is not re-run here.
- `largestRisk` = "Authentication at cutover: the tenant's Entra-only policy on SQL MI disables the SQL login the application uses today, so unless the application moves to a Microsoft Entra managed identity, with matching Entra users in both databases (which needs the instance's read access to Entra ID), the site cannot connect after the restore; defuse it by switching and testing the connection against a pre-production restore before the Sunday window." *(advisor)* — Addressed in rehearsal: the instance identity can read Microsoft Entra ID (EV-002), the application's managed identity has its Entra login (EV-003), and the application reached both databases over that identity (EV-013).

**➡️ Next actions**

1. Run the compatibility assessment of the source (the Azure Catalyst Azure SQL assessment, or the SSMS migration component as a DBA-side cross-check), keep the export with an instance-object inventory and signed exception list, and resolve blocking findings before the production backup (COM-002, P23-002 — Database architect).
2. Export the Azure role assignments of the identity that will run the Azure Catalyst wave on DMS — Contributor on the managed instance and the storage account, Reader on the resource group — and record target_permissions (COM-004, P23-003 — Security owner).
3. Capture a Query Store/DMV baseline on the source and check the 4 vCores against its peaks (COM-007 — Performance owner).
4. Have the business owner sign the outage change request with migration start, the freeze, as outage start, citing the rehearsal timings (P23-008 — Business owner).
5. Consider one rehearsal through the DMS migration activity itself: the rehearsal on record used the Log Replay Service directly, so it exercised neither the migration identity's roles (P23-003) nor DMS's own timing (P23-008) (Azure migration engineer).
6. Add each new artefact to the evidence register as a verified record with its repository path, sha256 and the rows it supports, then run this plan again (COM-012 — Migration PM).
7. At the production cutover, create the database users of the application's managed identity once the databases are restored: EV-003 records that they are created at cutover, and the rehearsal rollback deleted the migrated databases (EV-015) (Migration lead).

**🧮 Status basis per row**

| Prerequisite | Status | Basis | Accepted evidence |
| --- | --- | --- | --- |
| COM-001 | ✅ confirmed | `advisor_handoff:source_version; advisor_handoff:source_edition; advisor_handoff:source_os; advisor_handoff:source_location` | — |
| COM-002 | ❓ unknown | `not_assessed:feature_inventory_status; not_assessed:instance_object_inventory_status` | — |
| COM-003 | ✅ confirmed | `advisor_handoff:database_count; typed_answer:largest_database_size_gb; typed_answer:target_region; advisor_handoff:target_tier; verified_evidence:EV-001` | EV-001 |
| COM-004 | ❓ unknown | `not_assessed:target_permissions` | — |
| COM-005 | ✅ confirmed | `typed_answer:network_path_status; typed_answer:dns_status; verified_evidence:EV-004; verified_evidence:EV-005; verified_evidence:EV-012; verified_evidence:EV-013` | EV-004, EV-005, EV-012, EV-013 |
| COM-006 | ➖ not applicable | `applicability_false:tde_status=disabled; applicability_false:backup_encryption=none; verified_evidence:EV-007` | EV-007 |
| COM-007 | ❓ unknown | `not_assessed:performance_baseline_status` | — |
| COM-008 | ✅ confirmed | `advisor_handoff:downtime_tolerance; typed_answer:rpo; typed_answer:rto; verified_evidence:EV-010` | EV-010 |
| COM-009 | ✅ confirmed | `typed_answer:application_cutover_owner; verified_evidence:EV-003; verified_evidence:EV-013` | EV-003, EV-013 |
| COM-010 | ✅ confirmed | `typed_answer:validation_plan_status; verified_evidence:EV-014` | EV-014 |
| COM-011 | ✅ confirmed | `typed_answer:rollback_plan_status; verified_evidence:EV-015` | EV-015 |
| COM-012 | ✅ confirmed | `typed_answer:application_cutover_owner` | — |
| P23-001 | ✅ confirmed | `verified_evidence:EV-001` | EV-001 |
| P23-002 | ❓ unknown | `not_assessed:compatibility_assessment` | — |
| P23-003 | ❓ unknown | `not_assessed:migration_identity_azure_rbac` | — |
| P23-004 | ✅ confirmed | `verified_evidence:EV-002; verified_evidence:EV-007; verified_evidence:EV-011` | EV-002, EV-007, EV-011 |
| P23-005 | ➖ not applicable | `applicability_false:dms_backup_landing_zone=AZURE_BLOB_STORAGE` | — |
| P23-006 | ✅ confirmed | `verified_evidence:EV-009` | EV-009 |
| P23-007 | ➖ not applicable | `applicability_false:tde_status=disabled` | — |
| P23-008 | ❓ unknown | `not_assessed:signed_outage_change_request` | — |
| P23-009 | ➖ not applicable | `applicability_false:dms_backup_landing_zone=AZURE_BLOB_STORAGE` | — |

**🗂 Evidence register**

| Record | Type | Status | Collected (UTC) | Reference | Supports | Accepted on |
| --- | --- | --- | --- | --- | --- | --- |
| EV-001 | target_instance_state | verified | 2026-12-04T11:40:56Z | `artifacts/03-evidence/p23-001-instance.json` · sha256 `2529f13a6770…` | P23-001, COM-003 | COM-003, P23-001 |
| EV-002 | role_assignment_export | verified | 2026-12-04T11:43:42Z | `artifacts/03-evidence/com-004-roles.json` · sha256 `4bfc53111f68…` | COM-004, P23-004 | P23-004 |
| EV-003 | target_login_creation | verified | 2026-12-04T11:42:09Z | `artifacts/03-evidence/com-004-website-login.json` · sha256 `0befd20c83f3…` | COM-004, COM-009 | COM-009 |
| EV-004 | connectivity_test | verified | 2026-12-04T11:42:42Z | `artifacts/03-evidence/com-005-connectivity-onprem.json` · sha256 `71980c415d36…` | COM-005 | COM-005 |
| EV-005 | connectivity_test | verified | 2026-12-04T11:43:33Z | `artifacts/03-evidence/com-005-connectivity-appservice.json` · sha256 `877a907abc49…` | COM-005 | COM-005 |
| EV-006 | source_permission_check | verified | 2026-12-04T11:42:42Z | `artifacts/03-evidence/com-005-connectivity-onprem.json` · sha256 `71980c415d36…` | P23-003 | — |
| EV-007 | backup_header_check | verified | 2026-12-04T11:42:42Z | `artifacts/03-evidence/com-005-connectivity-onprem.json` · sha256 `71980c415d36…` | P23-004, COM-006 | COM-006, P23-004 |
| EV-008 | change_rate_measure | verified | 2026-12-04T11:42:42Z | `artifacts/03-evidence/com-005-connectivity-onprem.json` · sha256 `71980c415d36…` | COM-007 | — |
| EV-009 | provider_registration | verified | 2026-12-04T11:43:42Z | `artifacts/03-evidence/p23-006-provider.json` · sha256 `6d6a51b64a5e…` | P23-006 | P23-006 |
| EV-010 | freeze_rehearsal | verified | 2026-12-04T11:44:45Z | `artifacts/runs/2026-12-04_1256/05-freeze.json` · sha256 `dc6f5368cc99…` | COM-008 | COM-008 |
| EV-011 | final_backup_set | verified | 2026-12-04T11:46:36Z | `artifacts/runs/2026-12-04_1256/05-backup.json` · sha256 `6037f418cce1…` | P23-004, COM-007 | P23-004 |
| EV-012 | dry_run_restore | verified | 2026-12-04T11:49:08Z | `artifacts/runs/2026-12-04_1256/05-restore.json` · sha256 `025f23ae955e…` | P23-008, COM-007, COM-005 | COM-005 |
| EV-013 | application_switch_rehearsal | verified | 2026-12-04T11:51:05Z | `artifacts/runs/2026-12-04_1256/05-cutover.json` · sha256 `bf1283a97bde…` | COM-009, COM-005 | COM-005, COM-009 |
| EV-014 | data_validation_rehearsal | verified | 2026-12-04T11:53:21Z | `artifacts/runs/2026-12-04_1256/06-validation-script.json` · sha256 `1e274e786d45…` | COM-010 | COM-010 |
| EV-015 | rollback_rehearsal | verified | 2026-12-04T11:56:35Z | `artifacts/runs/2026-12-04_1256/07-rollback.json` · sha256 `c947f6453077…` | COM-011 | COM-011 |
| EV-016 | cutover_runbook | reported | 2026-12-04T10:40:52Z | `docs/08-cutover-runbook.md` · sha256 `69367451f7a0…` | COM-008, COM-010, COM-011, COM-012 | — |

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
