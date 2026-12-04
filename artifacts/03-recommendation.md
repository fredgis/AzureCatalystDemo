> **Preliminary recommendation — 2-database SQL Server 2014 Express estate, on-premises**
> **Azure SQL Managed Instance** via **DMS (offline)** · status **provisional** · confidence **low**
> KB **v3.15** · rules **v3.15** · commit **n/a** · evaluated **2026-12-04T20:00:23Z**

Managed PaaS is the stated model and Azure SQL Database is ruled out by the cross-database view and Service Broker, so managed instance via offline DMS is the recommended assessment path.

**Normalised profile**

| Field | Value | Input source |
| --- | --- | --- |
| `scope` | `FEW_DATABASES` | Derived from Step 1: 2 user databases |
| `intent` | `MIGRATE_NOW` | Customer answer |
| `driver` | `EOS_ESU` | Customer answer: SQL Server 2014 out of support |
| `source_location` | `ON_PREM` | Customer answer |
| `source_version` | `SQL2014` | Step 1 discovery |
| `source_edition` | `EXPRESS` | Step 1 discovery |
| `source_os` | `WINDOWS_SERVER_2012_OR_LATER` | Step 1 discovery: Windows Server 2019 |
| `management_model` | `MANAGED_PAAS` | Customer answer: no OS or server to manage |
| `kubernetes_model` | `NOT_APPLICABLE` | Derived: managed PaaS chosen |
| `feature_dependencies` | `Cross-DB queries`, `Service Broker/intra-instance` | DBA interview, confirmed with Catalyst SQL assessment |
| `feature_dependencies_state` | `ANSWERED` | DBA interview: none of FILESTREAM/FileTable, PolyBase, DTC, CLR, linked servers, SQL Agent |
| `ancillary_services` / `ancillary_services_state` | none / `NONE_CONFIRMED` | Customer answer: no SSIS, SSRS, SSAS |
| `tier_drivers_state` | `NONE_CONFIRMED` | Customer answer |
| `clr_permission_set` | `NOT_APPLICABLE` | DBA interview: no CLR assemblies |
| `size` | `UNDER_150_GB` | Step 1 discovery: largest database 6 MB |
| `database_count` | 2 | Step 1 discovery |
| `downtime` | `OFFLINE` | Customer answer: up to 1 hour, Sunday |
| `rpo` | No order may be lost | Customer answer |
| `rto` | Back in service within 1 hour | Customer answer |
| `target_region` | Sweden Central | Customer answer |
| `compliance` | `STANDARD_COMMERCIAL` | Customer answer |
| `network_bandwidth` | `GOOD_BANDWIDTH` | Customer answer |
| `mi_link_ports` | `NOT_APPLICABLE` | Not asked: MI Link refused by source version |
| `blob_https_reachability` | `BLOB_HTTPS_UNKNOWN` | Step 3 status: not tested |
| `recovery_model` | `SIMPLE` | DBA interview |
| `log_chain_status` | `CHAIN_BROKEN` | DBA interview: "no continuous log chain", recorded as not intact |
| `tde_status` | `TDE_NOT_ENABLED` | DBA interview |
| `source_permissions` | `SYSADMIN_AVAILABLE` | DBA interview |
| `authentication` | `MIXED_AUTH` | DBA interview: website uses a SQL login |
| `preview_acceptable` | `PREVIEW_ACCEPTED` | Customer answer |
| `performance` | not established | Step 3: performance baseline not measured |
| `evidence` | claims only | Step 1 assessment run: dependency tool true; performance, region and sign-off false |

**📋 Primary recommendation**

| | Recommendation |
| --- | --- |
| 🎯 **Target / tier** | Azure SQL Managed Instance · tier `unknown_requires_assessment` (General Purpose indicated by the stated answers; not certified without a baseline) |
| 🔁 **Migration method** | DMS (offline), orchestrated through the Azure Migrate waves |
| 👁️ **Target availability during sync** | not-present |
| ⏱️ **Business cutover downtime** | total migration time (not yet rehearsed against the 1-hour window) |
| 🧭 **Assess / orchestrate** | Azure Migrate (Catalyst waves) and modern DMS; Catalyst SQL assessment already run, sized as on-premises |
| 💰 **Cost view** | Cost levers only: Azure Hybrid Benefit if Software Assurance applies (not stated); SQL Server 2014 ESU status unknown; no estimate until sizing and pricing |

🥈 **Alternative** — SQL Server on Azure VM via DMS (offline); wins if the "no OS or server to manage" requirement is withdrawn, or if the Blob upload path fails and no SMB-share route for managed instance is proven.

**Phase A eligibility**

- **SQL VM** — `eligible`: no rule eliminates it; ranked below SQL MI because it contradicts the managed-PaaS model. `[MANAGEMENT-MODEL]`
- **AVS** — `excluded_by_preference`: no VMware-continuity requirement stated; technically available. `[MANAGEMENT-MODEL]`
- **SQL MI** — `eligible_with_remediation`: cross-DB queries and intra-instance Service Broker supported; no FILESTREAM, PolyBase, DTC, CLR, linked servers or SQL Agent. Website login moves to managed identity under the Entra-only policy. `[DEPENDENCY-INVENTORY]`
- **SQL DB** — `unsupported`: cross-database view and Service Broker on both databases. Catalyst rates it ConditionallySuitable, so refactoring would reopen it. `[DEPENDENCY-INVENTORY]`
- **Fabric SQL DB** — `unknown_requires_assessment`: end-of-support driver, so ranked below; the bundled knowledge base does not settle Fabric's cross-DB and Service Broker surface. `[FABRIC-TARGET]`
- **Arc-enabled SQL MI** — `excluded_by_preference`: managed PaaS stated, no Kubernetes or edge requirement; technically available. `[MANAGEMENT-MODEL]`
- **SQL Server container** — `excluded_by_preference`: a customer-operated engine conflicts with the managed-PaaS answer; technically available. `[MANAGEMENT-MODEL]`
- **Arc in-place** — `excluded_by_preference`: intent is to migrate now, so the assess-in-place path is not triggered. `[ARC-IN-PLACE]`

🔁 **Method gate** — DMS (offline): `unknown_requires_assessment` (backup upload path to Azure Blob not tested: `BLOB_HTTPS_UNKNOWN`) `[BACKUP-BLOB-PATH]`. Source sysadmin is confirmed, and offline DMS-MODE needs neither FULL recovery nor a log chain, so the Blob path is the only open gate. MI Link and LRS are unavailable; native restore is held on the same Blob question; BACPAC is held until its transport is stated.

🚧 **Blockers and required evidence**

- **Cross-DB view and Service Broker block Azure SQL Database as it stands** → keep the managed-instance route; refactoring would reopen SQL DB
- **MI Link refused: SQL Server 2014 is below 2016, and Express is outside its editions** → not needed for a 1-hour planned outage
- **Online DMS and LRS unavailable: SIMPLE recovery, no log chain** → not needed for a planned outage
- **Blob upload path untested** → HTTPS upload test at the largest database size, with transfer speed recorded
- **Performance baseline missing** → 7-day baseline (CPU, memory, IOPS, latency, log rate) before the tier is certified
- **Timed cutover not rehearsed** → full offline DMS rehearsal against the Sunday 1-hour window
- **Website SQL login versus Entra-only target policy** → website moves to managed identity before cutover
- **Catalyst TraceFlags warning** → list the flags and check managed-instance support
- **Target not yet provisioned; migration account rights not stated** → provision the instance and confirm Contributor on instance and storage
- **Both databases must land on one managed instance** → keeps the cross-DB view working

**Unknowns**

- Performance baseline not measured → managed-instance tier cannot be certified (MI-TIER)
- Blob upload path untested → DMS gate stays open (BACKUP-BLOB-PATH)
- Cutover timing untested against the 1-hour window → fit with the outage window unproven
- TraceFlags warning → which flags are set, and whether managed instance supports them
- 17 logins, types not stated → DMS skips Windows logins unless enabled
- SQL Server 2014 ESU enrolment unknown → on-premises ESU needs Azure Arc; ESU Year 3 ends 13 July 2027
- Website hosting target for .NET Framework 4.7.2 not named → card covers the database only
- Whether the data-access library supports the Entra authentication mode (code uses System.Data.SqlClient)
- Purpose of the local OS environment access in the code → not evaluated; not a SQL Server dependency
- Regional feature availability for Sweden Central → unverified

**Assumptions**

- Both databases migrate together to one managed instance, so the cross-DB view still resolves
- "No continuous log chain" under SIMPLE is recorded as not intact
- Scope and count come from discovery; the largest database is 6 MB
- No CLR assemblies in use, so the permission set does not apply
- The website stays on ASP.NET MVC 5 and .NET Framework 4.7.2; no framework upgrade
- The Entra-only policy on the managed instance is firm

**Largest risk** — The Blob upload path and the 1-hour offline window are both untested; a failed upload or an over-long rehearsal would slip the Sunday cutover.

**Next action** — Run the HTTPS upload test to Azure Blob at the largest database size, then a timed offline DMS rehearsal against the 1-hour window.

**Evidence links**

- SQL Server → Azure SQL Managed Instance: https://learn.microsoft.com/en-us/data-migration/sql-server/managed-instance/overview
- Azure Database Migration Service: https://learn.microsoft.com/en-us/azure/dms/dms-overview
- DMS supported scenarios: https://learn.microsoft.com/en-us/azure/dms/resource-scenario-status
- Backup to URL: https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/sql-server-backup-to-url
- Log Replay Service: https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/log-replay-service-migrate
- MI Link preparation: https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/managed-instance-link-preparation
- Azure Migrate SQL assessment: https://learn.microsoft.com/en-us/azure/migrate/how-to-create-azure-sql-assessment
- SQL Server 2014 lifecycle: https://learn.microsoft.com/en-us/lifecycle/products/sql-server-2014
- Caveat: DMS to managed instance is documented from SQL Server 2008. Regional availability and the Entra-only login change are unverified here.
