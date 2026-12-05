> **Preliminary recommendation — 2-database SQL Server 2014 Express estate, on-premises**
> **Azure SQL Managed Instance** via **Azure DMS (offline)** · status **provisional** · confidence **low**
> KB **v3.15** · rules **v3.15** · commit **n/a** · evaluated **2026-12-05T12:24:04Z**

Managed PaaS is the stated model and Azure SQL Database is ruled out by the confirmed cross-database view and Service Broker, so Managed Instance via offline DMS is the recommended assessment path.

**Normalised profile**

| Field | Value | Input source |
| --- | --- | --- |
| `scope` | `FEW_DATABASES` | Derived from Step 1 discovery: 2 user databases |
| `intent` | `MIGRATE_NOW` | Customer answer |
| `driver` | `EOS_ESU` | Customer answer: SQL Server 2014 out of support |
| `source_location` | `ON_PREM` | Customer answer |
| `source_version` | `SQL2014` | Step 1 discovery (build 12.3.6024.0) |
| `source_edition` | `EXPRESS` | Step 1 discovery |
| `source_os` | `WINDOWS_SERVER_2012_OR_LATER` | Step 1 discovery: Windows Server 2019 |
| `management_model` | `MANAGED_PAAS` | Customer answer |
| `kubernetes_model` | `NOT_APPLICABLE` | Derived: managed PaaS, no Kubernetes requirement |
| `feature_dependencies` | `Cross-database queries`, `Service Broker (intra-instance)` | DBA interview, confirmed by Step 1 Catalyst assessment |
| `feature_dependencies_state` | `ANSWERED` | DBA interview: FILESTREAM/FileTable, PolyBase, MSDTC, CLR, linked servers and SQL Agent confirmed absent |
| `ancillary_services` / `ancillary_services_state` | none / `NONE_CONFIRMED` | Customer answer: no SSIS, SSRS or SSAS |
| `tier_drivers_state` | `NONE_CONFIRMED` | Customer answer: light workload, no latency, IOPS, SLA or read-scale driver |
| `clr_permission_set` | `NOT_APPLICABLE` | DBA interview: no CLR |
| `size` | `UNDER_150_GB` | Step 1 discovery: largest database 6 MB |
| `database_count` | 2 | Step 1 discovery |
| `downtime` | `OFFLINE` | Customer answer: planned outage of up to 1 hour on a Sunday |
| `rpo` | No order may be lost | Customer answer: website frozen before the last backup |
| `rto` | Back in service within 1 hour | Customer answer |
| `target_region` | Sweden Central | Customer answer |
| `compliance` | `STANDARD_COMMERCIAL` | Customer answer |
| `network_bandwidth` | `GOOD_BANDWIDTH` | Customer answer |
| `mi_link_ports` | `NOT_APPLICABLE` | Not asked: MI Link already refused by SQL Server 2014 and Express edition |
| `blob_https_reachability` | `BLOB_HTTPS_UNKNOWN` | Input: upload path not tested yet |
| `recovery_model` | `SIMPLE` | DBA interview |
| `log_chain_status` | `CHAIN_BROKEN` | DBA interview: "no continuous log chain", recorded as not intact |
| `tde_status` | `TDE_NOT_ENABLED` | DBA interview |
| `source_permissions` | `SYSADMIN_AVAILABLE` | DBA interview |
| `authentication` | `MIXED_AUTH` | DBA interview: legacy website uses a SQL login |
| `preview_acceptable` | `PREVIEW_ACCEPTED` | Customer answer |
| `performance` | `null` (not measured) | Input: no performance baseline |
| `evidence` | dependencies tool `true`, performance measured `false` | Step 1 assessment ran; performance unmeasured per input. Region and sign-off not given |

Fields that do not apply here (Fabric constraints, tenant count, Arc batch size and version, Kubernetes engine) are omitted.

**📋 Primary recommendation**

| | Recommendation |
| --- | --- |
| 🎯 **Target / tier** | Azure SQL Managed Instance · General Purpose indicated; `unknown_requires_assessment` until the performance baseline is captured |
| 🔁 **Migration method** | Azure DMS, offline: one full backup per database, each in its own file |
| 👁️ **Target availability during sync** | not-present |
| ⏱️ **Business cutover downtime** | total migration time; not yet timed against the 1-hour window |
| 🧭 **Assess / orchestrate** | Azure Migrate (control plane, migration waves) with modern Azure DMS for data movement; the Catalyst SQL assessment exists but is sized as on-premises |
| 💰 **Cost view** | Cost levers only: Azure Hybrid Benefit if Software Assurance applies (not stated); SQL Server 2014 ESU needs Azure Arc and runs to 13 July 2027 if cutover slips. No estimate until sizing and pricing |

🥈 **Best alternative** — SQL Server on Azure VM via native backup/restore (local `.bak` copy); wins if the Blob upload path is blocked and no other route to Managed Instance is proven, or if the managed-PaaS requirement is withdrawn.

**🚫 Phase A eligibility**

- **SQL MI** — `eligible_with_remediation`: cross-database queries and same-instance Service Broker are supported, and none of the other dependencies are present. Remediation: the website's SQL login moves to managed identity (Entra-only policy); the Catalyst TraceFlags warning needs review. `[DEPENDENCY-INVENTORY]`
- **SQL DB** — `unsupported`: the cross-database three-part-name view and Service Broker block it as it stands. Catalyst rates it ConditionallySuitable; the rules govern, and a refactor would reopen it. `[DEPENDENCY-INVENTORY]`
- **SQL VM** — `eligible`: nothing eliminates it; ranked below MI because it contradicts the managed-PaaS answer. `[MANAGEMENT-MODEL]`
- **AVS** — `excluded_by_preference`: no VMware requirement stated; technically available. `[MANAGEMENT-MODEL]`
- **Fabric SQL DB** — `unsupported`: Service Broker is not supported on the Fabric SQL database surface, and the workload uses it. `[FABRIC-TARGET]`
- **Arc-enabled SQL MI** — `excluded_by_preference`: managed PaaS stated and no Kubernetes model chosen; technically available. `[MANAGEMENT-MODEL]`
- **SQL Server container** — `excluded_by_preference`: a customer-operated engine conflicts with the managed-PaaS answer; technically available. `[MANAGEMENT-MODEL]`
- **Arc in-place** — `excluded_by_preference`: intent is to migrate now, so the assess-in-place path is not triggered. `[ARC-IN-PLACE]`

MI and SQL VM are separated at ranking step 2 of `RANK-ORDER`: the managed-PaaS answer.

**🔁 Method gate** — Azure DMS (offline): `unknown_requires_assessment`. The offline gate reads no unknown field, but the backup staging route is untested (HTTPS upload to Azure Blob not tested, transfer speed unmeasured) and the P23 prerequisites are not in place (target not provisioned; migration-account Contributor rights not stated). `[BACKUP-BLOB-PATH]` `[DMS-MODE]`

Other methods for Managed Instance (see `methodCandidates` in the JSON):
- **DMS online (P24)** — `unavailable`: needs the FULL recovery model and an unbroken log chain; both databases are SIMPLE. Not needed for an offline window. `[DMS-MODE]`
- **MI Link (P08)** — `unavailable`: SQL Server 2014 is below 2016 `[MI-LINK-VERSION]`; Express is outside Enterprise, Standard and Developer `[MI-LINK-HOST]`. The target survives.
- **Log Replay Service (P09)** — `unavailable`: needs the FULL recovery model and a continuous log chain; both databases are SIMPLE.
- **Native backup/restore (P10)** — `unknown_requires_assessment`: Managed Instance restores from Blob, so the untested upload path holds it. Not chosen, because the stated orchestration is DMS. `[BACKUP-BLOB-PATH]`
- **Transactional replication (P13, secondary)** — `unavailable`: publisher must be SQL Server 2016 or later `[REPL-PUBLISHER]`.
- **BACPAC / SqlPackage (P11, secondary)** — `unknown_requires_assessment`: transport not stated; a Blob-staged import inherits the untested path, and a full-size import is untested.

**🚧 Blockers and required evidence**

- **Azure SQL Database and Fabric SQL DB: cross-database view and Service Broker** → keep both databases on one Managed Instance; SQL DB would need refactoring first.
- **MI Link: SQL Server 2014 and Express edition** → not needed for an offline window.
- **Online DMS and Log Replay Service: SIMPLE recovery, no continuous log chain** → offline only.
- **Blob upload path untested** → HTTPS upload test to Azure Blob with transfer speed recorded, or a proven SMB-share route for DMS.
- **Target Managed Instance not provisioned; migration-account rights not stated (P23)** → provision the instance and confirm Contributor on instance and storage.
- **No performance baseline** → 7-day CPU, memory, IOPS, storage latency and log-rate baseline, with about 20% headroom, before the tier is certified.
- **Cutover not rehearsed** → timed offline rehearsal (freeze, final backup, upload, restore, switch-over) against the Sunday 1-hour window.
- **Website SQL login versus Entra-only target policy** → website moves to managed identity before cutover; its connection string and System.Data.SqlClient usage change with it (Step 2 findings).
- **Catalyst TraceFlags warning** → list the trace flags and check Managed Instance support.
- **17 logins, types not stated** → inventory by type; DMS may skip Windows logins unless enabled.

**Unknowns**

- Performance baseline not measured → MI tier and vCores cannot be certified (`MI-TIER`).
- Blob upload path untested → holds the DMS staging route, native restore and BACPAC (`BACKUP-BLOB-PATH`).
- Cutover timing against the 1-hour window → fit unproven.
- TraceFlags warning → could block MI if a flag is unsupported.
- Login types (17) → size of the login remediation.
- Entra authentication support in the data-access stack (System.Data.SqlClient, 31 occurrences) → size of the website change.
- Express edition as a DMS backup source → not addressed by the bundled knowledge base; confirm in P23.
- SQL Server 2014 ESU enrolment → Catalyst reports ESU status Unknown.
- Website hosting target not named → this card covers the database only.
- Regional availability of Managed Instance and DMS in Sweden Central → unverified.
- Purpose of the local OS environment access in the data-access code → not evaluated; the input does not tie it to SQL Server.

**✅ Assumptions**

- Both databases move together to one Managed Instance, so the cross-database view still resolves.
- "No continuous log chain" under SIMPLE recovery is recorded as `CHAIN_BROKEN` (not intact).
- Scope and size are derived from Step 1 counts: 2 user databases, largest 6 MB.
- No CLR assemblies, so the permission set does not apply.
- The website stays on ASP.NET MVC 5 and .NET Framework 4.7.2 in this wave.
- The Entra-only Managed Instance policy is firm.
- Catalyst's ConditionallySuitable rating for Azure SQL Database does not override the rules, which rule it out as it stands.
- No cost estimate: cost levers only.

**⚠️ Largest risk** — The backup staging route to Azure Blob is untested and the one-hour Sunday window is unrehearsed, so a failed upload or a long rehearsal would push the cutover past its window.

**➡️ Next action** — Run the HTTPS upload test from the source network to Azure Blob and record the transfer speed; then provision the target and rehearse offline DMS against the window. The DMS readiness list (P23) can be built with `generate-migration-prerequisite-plan` if wanted; it has not been run.

**🔗 Evidence links**

- SQL Server → Azure SQL Managed Instance: https://learn.microsoft.com/en-us/data-migration/sql-server/managed-instance/overview
- Azure Database Migration Service: https://learn.microsoft.com/en-us/azure/dms/dms-overview
- Backup to URL: https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/sql-server-backup-to-url
- Log Replay Service: https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/log-replay-service-migrate
- Caveat: DMS to Managed Instance is documented from SQL Server 2008. Express as a source, Sweden Central availability and the Entra-only login change are not verified here.
- Knowledge base v3.15 used. To check for a newer release: `apm outdated`
