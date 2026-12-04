Knowledge base v3.15 (bundled, same commit as the skill) · rules v3.15

*Non-interactive rehearsal: no question was put to the user. The supplied profile stands in for the answers, and any field it does not give is recorded as `UNKNOWN`.*

---

> **Preliminary recommendation — two-database order application (SQL Server 2014 Express, on-premises)**
> **Azure SQL Managed Instance — General Purpose** via **Azure DMS (offline)** · status **provisional** · confidence **low**
> KB **v3.15** · rules **v3.15** · commit **n/a** · evaluated **2026-12-04T10:20:00Z**

Azure SQL Managed Instance is the recommended assessment path because it is the only fully managed target that keeps the cross-database view working unchanged, and an offline Azure DMS wave matches both the stated offline Sunday window and the orchestration already chosen.

**Why confidence is low** — two reasons, either of which is enough: the Blob upload path (`blob_https_reachability`) was not stated, which holds two candidate methods at `unknown_requires_assessment`; and the target depends on a remediation this profile surfaces and nobody has confirmed, namely moving the application from its SQL login to Microsoft Entra authentication.

**🧾 Normalised profile**

| Field | Recorded as | From the profile |
| --- | --- | --- |
| `scope` · `database_count` | `FEW_DATABASES` · `2` | two databases, about 3 MB each |
| `source_location` | `ON_PREM` | simulated on-premises server |
| `source_version` · `source_edition` | `SQL2014` · `EXPRESS` | SQL Server 2014 SP3 (12.0.6024), default instance, compatibility level 120 |
| `source_os` | `WINDOWS_SERVER_2012_OR_LATER` | Windows Server 2019 |
| `intent` · `driver` | `MIGRATE_NOW` · `EOS_ESU` | end of support of SQL Server 2014; application modernization also stated (see assumptions) |
| `management_model` · `kubernetes_model` | `MANAGED_PAAS` · `NOT_APPLICABLE` | fully managed PaaS; the Kubernetes question does not apply |
| `feature_dependencies` · state | `["cross-DB queries"]` · `ANSWERED` | a view in the order database reads the archive database. Confirmed not used: SQL Agent jobs, linked servers, SQL CLR, FILESTREAM/FileTable, PolyBase, DTC. Service Broker is enabled but not used |
| `clr_permission_set` | `NONE_CONFIRMED` | SQL CLR confirmed not used |
| `size` | `UNDER_150_GB` | about 3 MB per database |
| `downtime` | `OFFLINE` | planned window of up to one hour on a Sunday |
| `network_bandwidth` | `GOOD_BANDWIDTH` | private high-bandwidth link (virtual network peering) |
| `mi_link_ports` | `NOT_APPLICABLE` | not asked: MI Link is already ruled out by version and edition |
| `blob_https_reachability` | `BLOB_HTTPS_UNKNOWN` | not given |
| `compliance` · `target_region` | `STANDARD_COMMERCIAL` · EU region, not named | standard commercial, EU region |
| `preview_acceptable` | `PREVIEW_ACCEPTED` | the Azure Catalyst migration-wave orchestrator is in preview |
| `recovery_model` · `log_chain_status` | `SIMPLE` · `null` | SIMPLE on both databases; no log chain. The schema has no `NOT_APPLICABLE` value for the chain, so it is left `null` rather than invented |
| `tde_status` | `TDE_NOT_ENABLED` | no TDE (Express) |
| `source_permissions` · `authentication` | `SYSADMIN_AVAILABLE` · `MIXED_AUTH` | sysadmin available; mixed mode, the application uses one SQL login |
| `ancillary_services` · state | `[]` · `NONE_CONFIRMED` | no SSIS, SSRS or SSAS; no Windows logins used by the application |
| `tier_drivers_state` · `performance` | `NONE_CONFIRMED` · qualitative | no tier driver; light activity, not measured |
| `rpo` · `rto` | `UNKNOWN` | not given |
| Recorded with no schema field | — | no HA/DR on the source · tenant policy enforces Microsoft Entra-only authentication on SQL MI and private network access on storage accounts and key vaults · Azure Catalyst (Azure Migrate's new name) discovers, assesses and runs the migration wave with Azure DMS offline |

**📋 Primary recommendation**

| | Recommendation |
| --- | --- |
| 🎯 **Target / tier** | Azure SQL Managed Instance — **General Purpose** (vCores not sized: that needs a measured baseline) |
| 🔁 **Migration method** | Azure DMS (offline): full backups restored from the landing zone into the instance, one wave for both databases |
| 👁️ **Target availability during sync** | `not-present` — the databases do not exist on the target until the restore completes |
| ⏱️ **Business cutover downtime** | `total migration time` — in an offline migration the outage starts when the migration starts, and it has to fit the stated one-hour Sunday window; no duration is asserted before a rehearsal |
| 🧭 **Assess / orchestrate** | Control plane `azure-migrate`: Azure Catalyst (Azure Migrate's new name) for discovery and the Azure SQL assessment, then its migration wave (preview) driving modern Azure DMS offline. The SSMS 22 Migration Component is a GA, DBA-side cross-check, and sysadmin is available for it |
| 💰 **Cost view** | Cost levers only: the SQL MI free offer (one instance for 12 months, within its limits), Azure Hybrid Benefit only if Software Assurance licences exist elsewhere (the Express source is a free edition), reservations after sizing. No estimate until sizing and pricing are done |

**Why General Purpose, not Business Critical** — the tier drivers were confirmed absent: no low-latency writes, no high IOPS or log throughput, no strict SLA or zone redundancy, no read-scale replica, no intermittent usage, no multi-tenancy. Business Critical would win only if one of those appeared; Next-gen General Purpose only past 100 databases on the instance or with a configurable IOPS or memory need. `[MI-TIER]`

**🥈 Best alternative** — **SQL Server on Azure VM** via **Azure DMS (offline)**, path P25; wins if the application cannot be moved off its SQL login to Microsoft Entra authentication before the window (the stated Entra-only policy targets SQL MI), or if the fully managed PaaS requirement is relaxed.

**🚫 Phase A eligibility**

- **SQL MI** — `eligible_with_remediation`: the only dependency in use is a cross-database view, supported when both databases land on the same instance; the application must move to Microsoft Entra authentication because the tenant enforces Entra-only authentication on SQL MI. `[DEPENDENCY-INVENTORY]`
- **SQL Server on Azure VM** — `eligible`: maximum compatibility and never excluded by preference; ranked second because it brings back the OS, patching and backup work a managed PaaS model avoids. `[MANAGEMENT-MODEL]`
- **SQL DB** — `unsupported`: the view reads the other database through a three-part name, which Azure SQL Database cannot resolve; it would need the databases merged or the view refactored. `[DEPENDENCY-INVENTORY]`
- **SQL database in Fabric** — `unsupported`: the same cross-database dependency, on a narrower surface. The target itself is GA; the driver is not Fabric analytics. `[DEPENDENCY-INVENTORY]`
- **AVS** — `excluded_by_preference`: no VMware-continuity requirement or data-center-exit driver, and managed PaaS was requested. Technically compatible; its licence question was never reached. `[AVS-LICENSING]`
- **Arc-enabled SQL MI** — `excluded_by_preference`: no Kubernetes, edge or multi-cloud requirement. Can be revisited. `[MANAGEMENT-MODEL]`
- **SQL Server in a container** — `excluded_by_preference`: customer-operated HA, patching and backups conflict with managed PaaS. Can be revisited. `[MANAGEMENT-MODEL]`
- **Arc in place** — `excluded_by_preference`: the intent is to migrate now; Arc in place is a control plane, not a migration target. `[ARC-IN-PLACE]`

**Ranking** — SQL MI and SQL Server on Azure VM both survive step 1; step 2, the requested fully managed PaaS model, puts SQL MI first and settles it. `[RANK-ORDER]`

**🔁 Method gate** — Azure DMS (offline): `unknown_requires_assessment` (the blocking prerequisites of path P23 cannot be settled by any interview question: target instance provisioned, compatibility assessment, Azure RBAC for the migration identity, one backup per file in the landing zone, `Microsoft.DataMigration` provider registration, outage sized from migration start). Every input of `DMS-MODE` is stated and passes for the offline mode, so this hold is prerequisite-plan work and does not by itself lower confidence.

**🛠️ Methods considered for Azure SQL Managed Instance**

- **Azure DMS (offline)** — `unknown_requires_assessment`: fits the offline window and the stated Azure Catalyst wave orchestration; SQL Server 2014 is above its 2008 floor and sysadmin is available; held only by P23 · prerequisite path P23 — **recommended**
- **Native backup/restore** — `unknown_requires_assessment`: the simplest route for two very small databases and the strongest same-target fallback, but SQL MI restores only from Azure Blob Storage and the upload path is unstated `[BACKUP-BLOB-PATH]`; lost at step 2 to the stated DMS orchestration · P10
- **BACPAC / SqlPackage** — `unknown_requires_assessment`: size fits, but it is a secondary route; its schema assessment must cover the three-part-name view, and the Blob path is unstated if the file is staged in Blob · P11
- **Azure DMS (online)** — `unavailable`: both databases are in SIMPLE recovery and online DMS needs FULL with an unbroken log chain `[DMS-MODE]`; the offline window does not need it · P24
- **Log Replay Service** — `unavailable`: needs the FULL recovery model (P09-001); `[LRS-VERSION]` alone would pass, since 2014 is inside 2008–2022 · P09
- **MI Link** — `unavailable`: SQL Server 2014 is below the 2016 floor `[MI-LINK-VERSION]` and Express is not an eligible edition `[MI-LINK-HOST]` · P08
- **Transactional replication** — `unavailable`: an SQL MI subscriber needs a SQL Server 2016 or later publisher `[REPL-PUBLISHER]` · P13

No candidate reads `available` yet. Native backup/restore becomes a method you can hand to the prerequisite plan instead of DMS once the Blob upload path is confirmed; until then it is not offered that way.

**🚧 Blockers & required evidence**

- **Authentication on SQL MI** → move the application from its SQL login to a Microsoft Entra managed identity and create Entra users for it in both databases; the instance needs read access to Microsoft Entra ID before those principals can be created.
- **Blob upload path unverified** → prove HTTPS upload from the source to the storage account behind its private endpoint. On SQL Server 2014, BACKUP TO URL writes a page blob through a storage-account credential, so if policy rules out account keys, back up locally and upload with Entra-authorized AzCopy.
- **P23 prerequisites** → run the prerequisite plan for Azure DMS (offline).
- **Cross-database view** → restore both databases to the same instance under their current names and test the view.
- **Dependency evidence** → keep the Azure Catalyst Azure SQL assessment export, or an SSMS 22 Migration Component report: the "confirmed not used" list is a claim until an assessment backs it.
- **Not possible as the source stands** → MI Link (version, edition), online DMS and LRS (SIMPLE recovery), transactional replication (publisher below 2016), Azure SQL Database and SQL database in Fabric (three-part name).

**✅ Assumptions**

- The driver is recorded as `EOS_ESU`, stated first; application modernization was also stated, and no rule branches differently between the two.
- Azure Catalyst is Azure Migrate under its new name, as stated, and its preview migration wave drives Azure DMS offline. Knowledge base v3.15 documents Azure Migrate for discovery, assessment and business case and Azure DMS for data movement; it does not describe wave orchestration.
- Both databases keep their names and share one instance, so the three-part name resolves unchanged.
- The application's connection string moves to the instance endpoint during the switch to Entra authentication; no DNS alias keeping the old server name is planned. If one is, test TLS hostname validation against the instance certificate before the DNS change.
- The restore keeps compatibility level 120; raising it is a separate, tested modernization step.

**❓ Missing information that could change the decision**

- Blob HTTPS reachability → decides whether native backup/restore, the simplest fallback on the same target, becomes available.
- RPO and RTO → needed for the rollback plan and the go/no-go; never inferred from the offline window.
- The exact EU region → regional availability of SQL MI General Purpose and of the free offer.
- A measured baseline → vCore sizing; the tier itself is settled by the confirmed absence of tier drivers.
- Software Assurance entitlement → whether Azure Hybrid Benefit is a lever at all.

**🔌 Ancillary / remediations** — SQL Agent: none on Express, nothing to migrate · logins: the application's SQL login gives way to an Entra principal; a restore carries no logins, so drop or remap the database user left behind by the old SQL login · Service Broker: enabled but unused, no action · SSIS, SSRS, SSAS, linked servers, TDE: none.

**⚠️ Biggest risk** — authentication at cutover: the Entra-only policy on SQL MI disables the SQL login the application uses today, so the site cannot connect after the restore unless it has moved to a Microsoft Entra managed identity with matching users in both databases. Defuse it by switching and testing the connection against a pre-production restore before the Sunday window.

**Next action** — run the prerequisite plan for P23, and in parallel prove the application's Entra sign-in against a test restore.

**🔗 Evidence links**

- [Azure Database Migration Service](https://learn.microsoft.com/en-us/azure/dms/dms-overview) · [DMS supported scenarios](https://learn.microsoft.com/en-us/azure/dms/resource-scenario-status) — offline and online to SQL MI
- [SQL Server to SQL Managed Instance](https://learn.microsoft.com/en-us/data-migration/sql-server/managed-instance/overview) · [Azure Migrate SQL assessment](https://learn.microsoft.com/en-us/azure/migrate/how-to-create-azure-sql-assessment) · [SSMS 22 Migration Component](https://learn.microsoft.com/en-us/ssms/migrate/migrate-sql-server-azure-sql)
- [Managed Instance link](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/managed-instance-link-feature-overview) — 2016 floor · [Log Replay Service](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/log-replay-service-migrate) — FULL recovery · [Transactional replication with SQL MI](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/replication-transactional-overview) — 2016 publisher floor
- [Native restore to SQL MI](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/restore-sample-database-quickstart) · [Backup to URL](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/sql-server-backup-to-url) — page blob and account credential on 2014
- [Azure SQL feature comparison](https://learn.microsoft.com/en-us/azure/azure-sql/database/features-comparison) · [SQL Server 2014 lifecycle](https://learn.microsoft.com/en-us/lifecycle/products/sql-server-2014) · [SQL MI free offer](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/free-offer) · [Azure Hybrid Benefit](https://learn.microsoft.com/en-us/azure/azure-sql/azure-hybrid-benefit)
- Caveat: the Azure Catalyst migration-wave orchestration is in preview (accepted by the profile); Azure DMS and SQL MI General Purpose are GA.

---

The machine-readable form of this card is `03-recommendation.json` (conforms to the skill's `output.schema.json`).

The readiness plan for Azure SQL Managed Instance via Azure DMS (offline) was requested for this rehearsal: see `03-prerequisite-plan.md`.

This assessment used knowledge base v3.15. To check for a newer release: apm outdated
