# Migration prerequisite plan — Azure SQL Managed Instance — Modern DMS Offline

> **`unknown_requires_assessment`** · `0` blocker(s) missing · `8` blocker(s) unknown · `0` blocker(s) reported
> Prerequisite KB **`v1.11`** · path **`P23`** · target **`Azure SQL Managed Instance`** · evaluated **`2026-12-04T20:53:53Z`**

Not ready, and not known to be blocked: no applicable blocking prerequisite is known missing, but 8 applicable blocking prerequisites are unknown, so the verdict is `unknown_requires_assessment`. Compared with the earlier plan (`blocked`, one known-missing blocker), the verdict moved because the one known blocker now conflicts with step-4 evidence that cannot yet be re-verified.

**🧩 Route**

| | |
| --- | --- |
| Method path | `P23` — Azure SQL Managed Instance — Modern DMS Offline |
| Target family | Azure SQL Managed Instance |
| Platform overlays | none |

**📊 Readiness summary**

| Area | Confirmed | Reported | Missing | Unknown | Not applicable |
| --- | ---: | ---: | ---: | ---: | ---: |
| Common | 6 | 0 | 0 | 5 | 1 |
| P23 | 3 | 0 | 0 | 3 | 3 |
| **Total** | **9** | **0** | **0** | **8** | **4** |

No row is settled only by a stated claim the skill cannot check. Confirmed rows rest on typed answers or verified evidence, as stated, not verified against Azure.

**📋 Prerequisites**

| Area | Prerequisite | Status | Blocking | Owner | Evidence required | Official source |
| --- | --- | --- | :---: | --- | --- | --- |
| Common | COM-001 Source version, edition, OS, location | ✅ confirmed | yes | SQL platform owner | Sanitized inventory export and version/build query | [SQL Server migration overview](https://learn.microsoft.com/en-us/data-migration/sql-server/overview) |
| Common | COM-002 Feature and instance-object inventory | ✅ confirmed | yes | Database architect | Assessment export plus signed exception list | [Create an Azure SQL assessment](https://learn.microsoft.com/en-us/azure/migrate/how-to-create-azure-sql-assessment) |
| Common | COM-003 Target region, tier, capacity | ❓ unknown | yes | Azure/Fabric platform owner | Approved sizing record and quota/capacity evidence | [Azure SQL deployment options](https://learn.microsoft.com/en-us/azure/azure-sql/azure-sql-iaas-vs-paas-what-is-overview) |
| Common | COM-004 Least-privilege roles | ❓ unknown | yes | Security owner | Sanitized role assignment and database permission export | [Azure RBAC best practices](https://learn.microsoft.com/en-us/azure/role-based-access-control/best-practices) |
| Common | COM-005 Routing, DNS, firewall, service endpoints | ✅ confirmed | yes | Network owner | Timestamped connectivity tests from each required hop | [Azure Architecture Framework — network security](https://learn.microsoft.com/en-us/azure/well-architected/security/networking) |
| Common | COM-006 TDE, backup encryption, key custody | ➖ not applicable | yes | Security and DBA owners | Certificate metadata, escrow reference, test-restore evidence | [SQL Server encryption](https://learn.microsoft.com/en-us/sql/relational-databases/security/encryption/sql-server-encryption) |
| Common | COM-007 Performance baseline | ❓ unknown | yes | Performance owner | Query Store/DMV baseline and measured transfer test | [Query Store best practices](https://learn.microsoft.com/en-us/sql/relational-databases/performance/best-practice-with-the-query-store) |
| Common | COM-008 Downtime, RPO, RTO, go/no-go | ❓ unknown | yes | Business and service owners | Approved cutover acceptance criteria | [Reliability in the Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/reliability/) |
| Common | COM-009 Connection strings, drivers, switch sequence | ❓ unknown | yes | Application owner | Sanitized dependency map and owner-approved switch plan | [Azure SQL connectivity troubleshooting](https://learn.microsoft.com/en-us/azure/azure-sql/database/troubleshoot-common-connectivity-issues) |
| Common | COM-010 Technical and business validation | ✅ confirmed | yes | Test lead | Approved test plan, expected results, sign-off roles | [Monitor and tune SQL Server performance](https://learn.microsoft.com/en-us/sql/relational-databases/performance/monitor-and-tune-for-performance) |
| Common | COM-011 Rollback method and decision point | ✅ confirmed | yes | Migration lead | Rehearsed rollback runbook and signed decision matrix | [SQL Server backup and restore](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/back-up-and-restore-of-sql-server-databases) |
| Common | COM-012 Owners and evidence register | ✅ confirmed | no | Migration PM | Action register and evidence index | [Operational Excellence checklist](https://learn.microsoft.com/en-us/azure/well-architected/operational-excellence/checklist) |
| P23 | P23-001 Target instance provisioned | ✅ confirmed | yes | Azure migration engineer | `az sql mi show`: Succeeded, tier, vCores, subnet | [Create an Azure SQL Managed Instance](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/instance-create-quickstart) |
| P23 | P23-002 Compatibility assessment and instance-level scripts | ❓ unknown | yes | Database architect | Zero blocking findings; instance-level scripts applied to target | [SQL Server to Azure SQL Managed Instance migration overview](https://learn.microsoft.com/en-us/data-migration/sql-server/managed-instance/overview) |
| P23 | P23-003 Source sysadmin and Azure migration roles | ❓ unknown | yes | Security owner | sysadmin check; role assignment list for the migration identity | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | P23-004 One backup file per database, storage access | ✅ confirmed | yes | Storage owner | `RESTORE HEADERONLY` per file; storage IAM export | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | P23-005 Self-hosted runtime (SMB landing zone only) | ➖ not applicable | yes | Network owner | Runtime status; firewall record; `Test-NetConnection` | [Self-hosted integration runtime for SQL Server migrations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime) |
| P23 | P23-006 `Microsoft.DataMigration` registered | ✅ confirmed | yes | Azure migration engineer | `registrationState` returning Registered | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | P23-007 TDE certificate migration | ➖ not applicable | yes | Database architect | Certificate present on target before migration | [Migrate databases at scale using Azure PowerShell and CLI](https://learn.microsoft.com/en-us/azure/dms/migration-dms-powershell-cli) |
| P23 | P23-008 Outage window from migration start | ❓ unknown | yes | Business owner | Signed change request; dry run against the target | [Supported database migration scenarios](https://learn.microsoft.com/en-us/azure/dms/resource-scenario-status) |
| P23 | P23-009 Runtime auto-update | ➖ not applicable | no | Platform engineer | Auto-update setting export | [Self-hosted integration runtime — Recommendations](https://learn.microsoft.com/en-us/data-migration/sql-server/self-hosted-integration-runtime#recommendations) |

**🚧 Blocking actions**

1. **COM-009** — Commit the step-4 code (the cited commit is absent from this repository), hash each changed file as an evidence record, and answer `authentication_model` with a vocabulary value. Owner: application owner.
2. **COM-008** — Run a timed DMS offline rehearsal against the 1-hour window and settle downtime and RTO. Owner: migration lead.
3. **P23-008** — Sign the change request that counts the outage from migration start, and record the DMS dry-run restore duration. Owner: business owner.
4. **COM-007** — Capture the 7-day performance baseline in Azure Catalyst. Owner: performance owner.
5. **COM-003** — Record a sizing record for the target tier against that baseline, with presenter sign-off. Owner: Azure/Fabric platform owner.
6. **COM-004** — Answer `target_permissions` and export the migration identity's Azure roles. Owner: security owner.
7. **P23-003** — Evidence the Azure-side roles: Contributor on the instance and storage, Reader on the resource group. Owner: security owner.
8. **P23-002** — Generate and apply instance-level scripts for the 17 logins, deciding Windows-login handling. Owner: database architect.

**❓ Remaining unknowns**

- Performance baseline not captured; the General Purpose tier is indicated, not sized (COM-007, COM-003). Regional DMS availability in Sweden Central is unverified (COM-003).
- No timed DMS offline rehearsal exists. EV-013 to EV-018 come from a rehearsal that restored with Log Replay Service, so DMS downtime and RTO are unmeasured (COM-008, P23-008).
- Step-4 adapted code is not in the request, the repository or any commit here. The main-tree `Web.config` still holds a SQL login, and step 003 (App Service deployment) was skipped (COM-009).
- Advisor `MIXED_AUTH` conflicts with the typed `authentication_model` description. Both are exposed; neither was preferred (COM-009).
- Advisor says the Blob HTTPS upload is untested, but knownFacts says CONFIRMED and EV-014 records an HTTPS upload of both databases. No row in this plan consumes it, but the Advisor's DMS gate should be re-evaluated.
- Azure-side RBAC for the migration identity is not exported; the SQL MI Entra admin is set but not exported (COM-004, P23-003).
- 17 logins with types not stated; DMS skips Windows logins unless enabled (P23-002). Source trace flags not inventoried (COM-002).
- Connectivity from the DMS runtime, and any proxy or TLS inspection, is untested (COM-005).
- 17 `collectedAt` values in the request are exactly one hour earlier than the timestamps inside their artifacts. Carried as given; correct them in the request (COM-012).
- EV-020 (cutover runbook) is reported, not verified, and is accepted on no row.
- SQL Server 2014 ESU enrolment is not confirmed (Advisor unknown). It is not a row in this plan.

**🧾 Assumptions and inherited Advisor facts**

- Advisor handoff only; the run is non-interactive, so no question was put to the user. `target_permissions` was not answered — UNKNOWN.
- Typed answers are stated facts, not Azure-verified; this skill makes no network calls.
- COM-001 is confirmed from inherited Advisor fields; the exact source build was not given.
- Always Encrypted is treated as absent on the strength of the typed feature inventory (CONFIRMED); TDE is disabled and the backup set is unencrypted (EV-010).
- `rpo` '0' is treated as compatible because the source is frozen before the final backup (EV-013, EV-014).
- Method `DMS (offline)` resolves to P23 via its alias, and `dms_migration_mode=OFFLINE` is typed, so no disambiguation question was needed.
- The prior plan carried no evidence. Of the 20 records, 19 predate its evaluation at 2026-12-04T20:08:31Z; EV-019 (step 4) is the only record collected after it.
- sha256 values are of the file bytes as they sit on disk (CRLF). All 20 claimed hashes match. `chain.json` hashes match after LF normalization.
- Out of scope: the website hosting target and the ASP.NET MVC 5 framework; this plan covers the database only.
- Advisor facts carried: target, method and control plane; source version, edition, OS and location (direct); database count (direct); size band (replaced by typed 0.006 GB); MIXED_AUTH and BLOB_HTTPS_UNKNOWN (both in conflict, exposed); TDE disabled; sysadmin available; SIMPLE recovery and broken log chain (no effect on P23 rows). Full list in the JSON `inheritedAdvisorFacts`.

**➡️ Next actions**

1. Commit the step-4 code, record the sha256 of each changed file as a new evidence record, and answer `authentication_model` (COM-009). Owner: application owner.
2. Run a timed DMS offline rehearsal against the 1-hour window: freeze, final backup, upload, restore, switch-over (COM-008, P23-008). Owner: migration lead.
3. Sign the change request that counts the outage from migration start, and the go/no-go authority (P23-008, COM-008). Owner: business owner with the presenter.
4. Capture the 7-day performance baseline in Azure Catalyst and record a sizing record for the target tier (COM-003, COM-007). Owner: performance owner.
5. Export the Azure RBAC assignments for the migration identity at instance, storage and resource-group scope, and answer `target_permissions` (COM-004, P23-003). Owner: security owner.
6. Generate and apply instance-level scripts for the 17 logins (P23-002). Owner: database architect.
7. Correct the 17 `collectedAt` values in `prerequisite-request.json` to the artifacts' own timestamps and re-run the evidence pack (COM-012). Owner: migration PM.
8. Re-run the Advisor on the Blob HTTPS evidence (EV-014) to settle the conflicting value. Owner: migration lead.
9. Re-run this skill once items 1–6 have evidence. Owner: migration lead.

**🧪 Evidence register (sha256 checked against each file)**

| ID | Type | Status | Supports | Collected (as given, UTC) | Reference | sha256 |
| --- | --- | --- | --- | --- | --- | --- |
| EV-001 | compatibility_assessment | verified | COM-002, P23-002 | 2026-12-04T19:02:00Z | artifacts/03-input/recommend-profile.json | de628ce92b6f4810441017c0dc11b8f081e8ed6faba424ea634ca5bce44f4cb1 |
| EV-002 | instance_object_inventory | verified | COM-002, P23-002 | 2026-12-04T18:59:43Z | artifacts/03-input/recommend-profile.json | de628ce92b6f4810441017c0dc11b8f081e8ed6faba424ea634ca5bce44f4cb1 |
| EV-003 | code_analysis | verified | COM-009 | 2026-12-04T18:20:02Z | artifacts/02-code-insights/repos/contoso-orders/report.json | 274d30252fda5430f67782760f47093b4b33cfd9102d8ee6d88305fb92e06278 |
| EV-004 | target_instance_state | verified | P23-001, COM-003 | 2026-12-04T14:02:44Z | artifacts/03-evidence/p23-001-instance.json | 70157016405d5bb7cb11910d6b9286eb86d8916db0a86a62d68cbd470fcdc58e |
| EV-005 | role_assignment_export | verified | COM-004, P23-003, P23-004 | 2026-12-04T14:07:01Z | artifacts/03-evidence/com-004-roles.json | eda66162bef65670c41865ab3d2a9fa90be4d2078d5fa11c2be2facd33726abc |
| EV-006 | target_login_creation | verified | COM-004, COM-009 | 2026-12-04T14:04:28Z | artifacts/03-evidence/com-004-website-login.json | 33254b5bbb3ffb5b454086a28fcde330fda06902e0403e11527c21c19aa19261 |
| EV-007 | connectivity_test | verified | COM-005 | 2026-12-04T14:05:59Z | artifacts/03-evidence/com-005-connectivity-onprem.json | 612fb1431996a54d6bf6a16e3767a920d6bc82d60c898941b71207ddd11455e6 |
| EV-008 | connectivity_test | verified | COM-005 | 2026-12-04T14:06:53Z | artifacts/03-evidence/com-005-connectivity-appservice.json | e4708d996583e24e9a1a57114a4cc9a490ea45c0c45e4a49b274c1430e070bb7 |
| EV-009 | source_permission_check | verified | P23-003 | 2026-12-04T14:05:59Z | artifacts/03-evidence/com-005-connectivity-onprem.json | 612fb1431996a54d6bf6a16e3767a920d6bc82d60c898941b71207ddd11455e6 |
| EV-010 | backup_header_check | verified | P23-004, COM-006 | 2026-12-04T14:05:59Z | artifacts/03-evidence/com-005-connectivity-onprem.json | 612fb1431996a54d6bf6a16e3767a920d6bc82d60c898941b71207ddd11455e6 |
| EV-011 | change_rate_measure | verified | COM-007 | 2026-12-04T14:05:59Z | artifacts/03-evidence/com-005-connectivity-onprem.json | 612fb1431996a54d6bf6a16e3767a920d6bc82d60c898941b71207ddd11455e6 |
| EV-012 | provider_registration | verified | P23-006 | 2026-12-04T14:07:01Z | artifacts/03-evidence/p23-006-provider.json | 282306fa63c97e45895221b405b31eeca73d83451723ccff4a204fa30773142a |
| EV-013 | freeze_rehearsal | verified | COM-008 | 2026-12-04T10:44:45Z | artifacts/runs/2026-12-04_1256/05-freeze.json | dc6f5368cc99fd6cf7e8c26c81394febc719c35c8225d84f5a754a8e9feef3b7 |
| EV-014 | final_backup_set | verified | P23-004, COM-007 | 2026-12-04T10:46:36Z | artifacts/runs/2026-12-04_1256/05-backup.json | 6037f418cce186f85654cf8c44c7dc8064caab8064f094a95e3fd6e12cf88683 |
| EV-015 | dry_run_restore (Log Replay Service) | verified | P23-008, COM-007, COM-005 | 2026-12-04T10:49:08Z | artifacts/runs/2026-12-04_1256/05-restore.json | 025f23ae955ef630531d0c015c8a27d5138f49deabfb4efacf4ef7dd5e2831f3 |
| EV-016 | application_switch_rehearsal | verified | COM-009, COM-005 | 2026-12-04T10:51:05Z | artifacts/runs/2026-12-04_1256/05-cutover.json | bf1283a97bdec19431a908b4d454d526d9b4bbd6d913ab233526b09a6b4c390e |
| EV-017 | data_validation_rehearsal | verified | COM-010 | 2026-12-04T10:53:21Z | artifacts/runs/2026-12-04_1256/06-validation-script.json | 1e274e786d45b0cfb3aebe9058807b3ce7ecc576e4ab851cdee99f995d0ff5e7 |
| EV-018 | rollback_rehearsal | verified | COM-011 | 2026-12-04T10:56:35Z | artifacts/runs/2026-12-04_1256/07-rollback.json | c947f6453077001acc89d0d982bd7518c439cd2490d9294002b10fb6de0e0ab9 |
| EV-019 | application_switch_plan (step 4) | verified | COM-009 | 2026-12-04T19:36:57Z | artifacts/04-modernization-plan/tasks.json | 3d751765079c893f2f87b758cf5f0108e4c4e03a17724af879765d3d3c9c7077 |
| EV-020 | cutover_runbook | **reported** | COM-008, COM-010, COM-011, COM-012 | 2026-12-04T09:40:52Z | docs/08-cutover-runbook.md | 69367451f7a0e37df08c692eb3d5dba0701bc6b929eeb8690159909b6205e3e6 |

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
