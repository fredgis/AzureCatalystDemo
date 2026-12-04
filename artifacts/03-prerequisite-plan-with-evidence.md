> **Migration prerequisite plan — `Azure SQL Managed Instance — Modern DMS Offline`**
> **`unknown_requires_assessment`** · `0` blocker(s) missing · `10` blocker(s) unknown · `0` blocker(s) reported
> Prerequisite KB **`v1.11`** · path **`P23`** · target **`Azure SQL Managed Instance`** · evaluated **`2026-12-04T15:09:00Z`**

Not ready: no blocker is known missing, but ten blocking prerequisites are still unestablished, so the verdict is `unknown_requires_assessment`, not `ready` or `ready_with_conditions`.

Prerequisite KB v1.11 · schema 1.0 · path catalog 1.0  
Handoff from `recommend-migration-path` (KB v3.15 · rules v3.15, evaluated 2026-12-04T10:20:00Z): Azure SQL Managed Instance — General Purpose via Azure DMS (offline) · `provisional` · confidence `low` · control plane `azure-migrate`  
*Non-interactive run: no question was put to the user. Typed answers come from the request; questions with no answer are recorded `UNKNOWN`.*

**🧩 Route**

| | |
| --- | --- |
| Method path | `P23` — Azure SQL Managed Instance — Modern DMS Offline (Microsoft-supported) |
| Target family | `Azure SQL Managed Instance` · tier General Purpose |
| Platform overlays | none |

**📊 Readiness summary**

| Area | Confirmed | Reported | Missing | Unknown | Not applicable |
| --- | ---: | ---: | ---: | ---: | ---: |
| Common | 5 | 0 | 0 | 6 | 1 |
| P23 | 2 | 0 | 0 | 4 | 3 |
| **Total** | **7** | **0** | **0** | **10** | **4** |

Reported items are counted apart from confirmed ones. A plan with reported blockers reaches `ready_with_conditions` at best and never `ready`. This plan has none.

**📋 Prerequisites**

| Area | Prerequisite | Status | Blocking | Owner | Evidence required | Official source |
| --- | --- | --- | :---: | --- | --- | --- |
| Common | **COM-001** — Source version, edition, OS and location | ✅ confirmed | yes | SQL platform owner | Sanitized inventory export and version/build query; build not yet recorded | [SQL Server migration overview](https://learn.microsoft.com/en-us/data-migration/sql-server/overview) |
| Common | **COM-002** — Database-feature and instance-object inventory | ❓ unknown | yes | Database architect | Assessment export plus signed exception list | [Create an Azure SQL assessment](https://learn.microsoft.com/en-us/azure/migrate/how-to-create-azure-sql-assessment) |
| Common | **COM-003** — Target region, tier, sizing and capacity | ❓ unknown | yes | Azure/Fabric platform owner | Approved sizing record and quota/capacity evidence | [Azure SQL deployment options](https://learn.microsoft.com/en-us/azure/azure-sql/azure-sql-iaas-vs-paas-what-is-overview) |
| Common | **COM-004** — Least-privilege source, target and Azure roles | ❓ unknown | yes | Security owner | Role export covering the migration identity; target_permissions not answered | [Azure RBAC best practices](https://learn.microsoft.com/en-us/azure/role-based-access-control/best-practices) |
| Common | **COM-005** — Routing, DNS and firewall from the migration runtime | ✅ confirmed | yes | Network owner | Timestamped connectivity tests from each hop (EV-004, EV-005) | [Azure Architecture Framework — network security](https://learn.microsoft.com/en-us/azure/well-architected/security/networking) |
| Common | **COM-006** — TDE, backup encryption and key dependencies | ➖ not applicable | yes | Security and DBA owners | Not applicable: no TDE and no encrypted backups | [SQL Server encryption](https://learn.microsoft.com/en-us/sql/relational-databases/security/encryption/sql-server-encryption) |
| Common | **COM-007** — Performance baseline and change rate | ❓ unknown | yes | Performance owner | Query Store/DMV baseline and measured transfer test | [Query Store best practices](https://learn.microsoft.com/en-us/sql/relational-databases/performance/best-practice-with-the-query-store) |
| Common | **COM-008** — Downtime, RPO, RTO and go/no-go authority | ❓ unknown | yes | Business and service owners | Approved cutover acceptance criteria | [Reliability in the Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/reliability/) |
| Common | **COM-009** — Connection strings, jobs and traffic-switch plan | ❓ unknown | yes | Application owner | Owner-approved switch plan and dependency map; authentication conflict open | [Azure SQL connectivity troubleshooting](https://learn.microsoft.com/en-us/azure/azure-sql/database/troubleshoot-common-connectivity-issues) |
| Common | **COM-010** — Technical and business validation | ✅ confirmed | yes | Test lead | Approved test plan and sign-off roles (typed CONFIRMED; row counts match, EV-014) | [Monitor and tune SQL Server performance](https://learn.microsoft.com/en-us/sql/relational-databases/performance/monitor-and-tune-for-performance) |
| Common | **COM-011** — Rollback method and decision point | ✅ confirmed | yes | Migration lead | Rollback rehearsed (EV-015); signed decision matrix to retain | [SQL Server backup and restore](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/back-up-and-restore-of-sql-server-databases) |
| Common | **COM-012** — Owners and evidence register | ✅ confirmed | no | Migration PM | Action register and evidence index (EV-001 to EV-016) | [Operational Excellence checklist](https://learn.microsoft.com/en-us/azure/well-architected/operational-excellence/checklist) |
| P23 | **P23-001** — Target instance provisioned | ✅ confirmed | yes | Azure migration engineer | `az sql mi show`: Succeeded, tier, vCores and subnet (EV-001) | [Create an Azure SQL Managed Instance](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/instance-create-quickstart) |
| P23 | **P23-002** — Compatibility assessment with zero blocking findings | ❓ unknown | yes | Database architect | Assessment report and instance-object scripts verified on the instance | [SQL Server to Azure SQL MI overview](https://learn.microsoft.com/en-us/data-migration/sql-server/managed-instance/overview) |
| P23 | **P23-003** — Source sysadmin and migration identity RBAC | ❓ unknown | yes | Security owner | Source sysadmin verified (EV-006); migration identity role assignments still expected | [Migrate databases at scale](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-004** — One backup set per file | ❓ unknown | yes | Storage owner | RESTORE HEADERONLY covers one of two files (EV-007); second file still expected | [Migrate databases at scale](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-005** — Self-hosted integration runtime | ➖ not applicable | yes | Network owner | Not applicable: backups in Blob storage (EV-011) | [Self-hosted integration runtime](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime) |
| P23 | **P23-006** — `Microsoft.DataMigration` registered | ✅ confirmed | yes | Azure migration engineer | Registered (EV-009) | [Migrate databases at scale](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-007** — TDE certificate migration | ➖ not applicable | yes | Database architect | Not applicable: no database uses TDE (EV-004) | [Migrate databases at scale](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | **P23-008** — Outage window sized from migration start | ❓ unknown | yes | Business owner | Signed change request and a dry run through the DMS offline path (EV-012 used Log Replay Service) | [Supported database migration scenarios](https://learn.microsoft.com/en-us/azure/dms/resource-scenario-status) |
| P23 | **P23-009** — Self-hosted integration runtime auto-update | ➖ not applicable | no | Platform engineer | Not applicable: no self-hosted integration runtime | [SHIR — Recommendations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime#recommendations) |

**🚧 Blocking actions**

1. `P23-008` ❓ — Sign the change request recording migration start as outage start, and run a dry run through the DMS offline path (Business owner, with Azure migration engineer). The rehearsal used Log Replay Service (EV-012).
2. `P23-004` ❓ — Attach RESTORE HEADERONLY output for the second database's backup file (Storage owner). The first file is covered by EV-007.
3. `P23-003` ❓ — Export the migration identity's role assignments: Contributor on the instance and storage account, Reader on the resource group (Security owner).
4. `COM-004` ❓ — Answer target_permissions and attach the same export (Security owner). Directory Readers is now held (EV-002).
5. `COM-009` ❓ — Confirm that the replacement website goes live, record authentication_model, and obtain the owner-approved switch plan and dependency map (Application owner). The Advisor's MIXED_AUTH conflicts with EV-013.
6. `COM-002` and `P23-002` ❓ — Run the Azure Catalyst Azure SQL assessment, keep the export with a signed exception list, and record the feature and instance-object inventories (Database architect).
7. `COM-007` ❓ — Capture a Query Store/DMV baseline and a measured transfer test (Performance owner).
8. `COM-003` ❓ — Approve a sizing record for General Purpose 4 vCores against the baseline, and record quota and capacity (Azure/Fabric platform owner).
9. `COM-008` ❓ — State RPO and RTO in the business's own units, check them against the rehearsal timings, and sign the acceptance criteria and go/no-go authority (Business and service owners).

**❓ Remaining unknowns**

- `COM-002` — no assessment export or instance-object inventory; a dependency nobody listed can still stop the cutover.
- `COM-003` — tier not sized against a baseline, and no quota or capacity record.
- `COM-004` — target_permissions not answered; the migration identity's Azure roles are not in the export.
- `COM-007` — no Query Store or DMV baseline; no sizing basis.
- `COM-008` — RPO and RTO not expressed as compatible or incompatible; no signed acceptance criteria.
- `COM-009` — authentication conflict unresolved; no owner-approved switch plan or dependency map.
- `P23-002` — no compatibility assessment with zero blocking findings.
- `P23-003` — the migration identity's Azure RBAC is not evidenced; the source sysadmin check is verified.
- `P23-004` — one of two backup files has its header check recorded.
- `P23-008` — no signed change request, and the dry run did not use DMS.

**🧾 Assumptions and inherited Advisor facts**

- Non-interactive run; typed answers come from the request's knownFacts. All 16 evidence hashes match their files (13 distinct files, SHA-256) — basis: hash check.
- The verified records come from the demo environment (demo.ps1). They prove the demo target and rehearsals; production needs the same checks — basis: EV-001 to EV-015 origin.
- Typed CONFIRMED answers for network, DNS, validation and rollback are accepted as stated, as the question mapping requires. The approved test plan and signed decision matrix are not in the evidence — basis: knownFacts.
- The rehearsal restored with Log Replay Service and moved backups by upload. Azure DMS offline, the method P23 names, was not run — basis: EV-012 tool.
- Azure Catalyst is Azure Migrate under its new name; its migration-wave orchestration is preview. P23 itself is Microsoft-supported. No control-plane overlay is attached — basis: Advisor handoff.
- `largest_database_size_gb` is 0.006 (measured, EV-004), replacing the earlier 0.003 estimate — basis: EV-004.
- Evidence IDs are renumbered; EV-001 to EV-016 are not comparable to the earlier brief items — basis: this plan.
- COM-006 is not applicable: TDE is disabled and the backups were written without encryption — basis: EV-004, EV-007, EV-011.
- Inherited from the Advisor: target Azure SQL Managed Instance, tier General Purpose, method Azure DMS (offline) (alias of P23), control plane `azure-migrate`, `provisional`, confidence `low`, source SQL 2014 Express on-premises, `MIXED_AUTH` (conflict exposed under COM-009), `OFFLINE` downtime, 2 databases, sysadmin available.

**➡️ Next actions**

1. Run one Azure DMS offline dry run against the instance, not Log Replay Service, and record freeze-to-online timing (P23-008, P23-002; Azure migration engineer).
2. Run RESTORE HEADERONLY on the second database's backup file and attach the output (P23-004; Storage owner).
3. Answer target_permissions and export the migration identity's Contributor and Reader assignments (COM-004, P23-003; Security owner).
4. Run the Azure Catalyst Azure SQL assessment, keep the export with a signed exception list, and record the feature and instance-object inventories (COM-002, P23-002; Database architect).
5. Confirm that the replacement website is the production application, record authentication_model, and obtain the owner-approved switch plan and dependency map (COM-009; Application owner).
6. Capture a Query Store/DMV baseline and an approved sizing record for General Purpose 4 vCores (COM-007, COM-003; Performance owner and Azure/Fabric platform owner).
7. State RPO and RTO in the business's own units, check them against the rehearsal timings, and sign the acceptance criteria and go/no-go authority (COM-008; Business and service owners).
8. Sign the change request that records migration start as outage start (P23-008; Business owner).
9. Repeat these checks on the production target before any go decision (Migration lead).

**🗂️ Evidence register**

| ID | Type | Status | Collected (UTC) | Reference (sha256 verified) | Supports |
| --- | --- | --- | --- | --- | --- |
| EV-001 | target_instance_state | verified | 2026-12-04T15:02:44Z | `artifacts/03-evidence/p23-001-instance.json` · `70157016405d5bb7cb11910d6b9286eb86d8916db0a86a62d68cbd470fcdc58e` | P23-001, COM-003 |
| EV-002 | role_assignment_export | verified | 2026-12-04T15:07:01Z | `artifacts/03-evidence/com-004-roles.json` · `eda66162bef65670c41865ab3d2a9fa90be4d2078d5fa11c2be2facd33726abc` | COM-004, P23-004 |
| EV-003 | target_login_creation | verified | 2026-12-04T15:04:28Z | `artifacts/03-evidence/com-004-website-login.json` · `33254b5bbb3ffb5b454086a28fcde330fda06902e0403e11527c21c19aa19261` | COM-004, COM-009 |
| EV-004 | connectivity_test | verified | 2026-12-04T15:05:59Z | `artifacts/03-evidence/com-005-connectivity-onprem.json` · `612fb1431996a54d6bf6a16e3767a920d6bc82d60c898941b71207ddd11455e6` | COM-005 |
| EV-005 | connectivity_test | verified | 2026-12-04T15:06:53Z | `artifacts/03-evidence/com-005-connectivity-appservice.json` · `e4708d996583e24e9a1a57114a4cc9a490ea45c0c45e4a49b274c1430e070bb7` | COM-005 |
| EV-006 | source_permission_check | verified | 2026-12-04T15:05:59Z | `artifacts/03-evidence/com-005-connectivity-onprem.json` · `612fb1431996a54d6bf6a16e3767a920d6bc82d60c898941b71207ddd11455e6` | P23-003 |
| EV-007 | backup_header_check | verified | 2026-12-04T15:05:59Z | `artifacts/03-evidence/com-005-connectivity-onprem.json` · `612fb1431996a54d6bf6a16e3767a920d6bc82d60c898941b71207ddd11455e6` | P23-004, COM-006 |
| EV-008 | change_rate_measure | verified | 2026-12-04T15:05:59Z | `artifacts/03-evidence/com-005-connectivity-onprem.json` · `612fb1431996a54d6bf6a16e3767a920d6bc82d60c898941b71207ddd11455e6` | COM-007 |
| EV-009 | provider_registration | verified | 2026-12-04T15:07:01Z | `artifacts/03-evidence/p23-006-provider.json` · `282306fa63c97e45895221b405b31eeca73d83451723ccff4a204fa30773142a` | P23-006 |
| EV-010 | freeze_rehearsal | verified | 2026-12-04T11:44:45Z | `artifacts/runs/2026-12-04_1256/05-freeze.json` · `dc6f5368cc99fd6cf7e8c26c81394febc719c35c8225d84f5a754a8e9feef3b7` | COM-008 |
| EV-011 | final_backup_set | verified | 2026-12-04T11:46:36Z | `artifacts/runs/2026-12-04_1256/05-backup.json` · `6037f418cce186f85654cf8c44c7dc8064caab8064f094a95e3fd6e12cf88683` | P23-004, COM-007 |
| EV-012 | dry_run_restore | verified | 2026-12-04T11:49:08Z | `artifacts/runs/2026-12-04_1256/05-restore.json` · `025f23ae955ef630531d0c015c8a27d5138f49deabfb4efacf4ef7dd5e2831f3` | P23-008, COM-007, COM-005 |
| EV-013 | application_switch_rehearsal | verified | 2026-12-04T11:51:05Z | `artifacts/runs/2026-12-04_1256/05-cutover.json` · `bf1283a97bdec19431a908b4d454d526d9b4bbd6d913ab233526b09a6b4c390e` | COM-009, COM-005 |
| EV-014 | data_validation_rehearsal | verified | 2026-12-04T11:53:21Z | `artifacts/runs/2026-12-04_1256/06-validation-script.json` · `1e274e786d45b0cfb3aebe9058807b3ce7ecc576e4ab851cdee99f995d0ff5e7` | COM-010 |
| EV-015 | rollback_rehearsal | verified | 2026-12-04T11:56:35Z | `artifacts/runs/2026-12-04_1256/07-rollback.json` · `c947f6453077001acc89d0d982bd7518c439cd2490d9294002b10fb6de0e0ab9` | COM-011 |
| EV-016 | cutover_runbook | reported | 2026-12-04T10:40:52Z | `docs/08-cutover-runbook.md` · `69367451f7a0e37df08c692eb3d5dba0701bc6b929eeb8690159909b6205e3e6` | COM-008, COM-010, COM-011, COM-012 |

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
