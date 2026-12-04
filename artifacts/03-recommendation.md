# Recommendation card: SQL Server 2014 Express, 2 databases (orders and archive)

> **Shortlist: no target confirmed**
> **Azure SQL Managed Instance** held · **SQL Server on Azure VM** eligible · status **shortlist** · confidence **low**
> KB **v3.15** (bundled) · rules **v3.15** · commit **n/a** · evaluated **2026-12-04T19:40:01Z**

No target can be primary yet. Azure SQL Database is unsupported as it stands. Managed Instance is the only managed-PaaS family left, but it cannot be primary until a dependency inventory settles features the input never answered. An `unknown_requires_assessment` family cannot be primary (A1), so this card returns a shortlist.

**📋 Shortlist** (best first)

1. **Azure SQL Managed Instance**, held (`unknown_requires_assessment`). Stands: the only managed-PaaS family not refused; Catalyst rates both databases Suitable on it. Separated by a dependency inventory covering FILESTREAM/FileTable, PolyBase, DTC, SQL CLR, linked servers, SQL Agent jobs, the Service Broker scope and trace flags, plus TDE, source sysadmin and a Blob upload test. If none blocks, it becomes primary; its tier still needs a performance baseline.
2. **SQL database in Fabric**, held (`unknown_requires_assessment`). Stands: a GA managed target that no stated fact refuses. Separated by evidence that its SQL surface supports the cross-database references and Service Broker, and a usable ingestion path. Ranked lower because the driver is end of support, not analytics (`FABRIC-TARGET`).
3. **SQL Server on Azure VM**, eligible. No rule eliminates it, but it contradicts the managed-PaaS answer ("no server to manage"), so it ranks last. It is the fallback only if both PaaS families are refused, with the customer's sign-off.

**🚫 Phase A eligibility**

- **SQL MI**: `unknown_requires_assessment`. FILESTREAM, PolyBase, DTC, SQL CLR, linked servers and SQL Agent use are not answered. Catalyst reports Service Broker and cross-database references, which Managed Instance supports. `[DEPENDENCY-INVENTORY]`
- **SQL DB**: `unsupported`. Catalyst reports cross-database references in the orders database and Service Broker in both databases; A1 rules this out as it stands. Catalyst's "ConditionallySuitable" label means refactoring would be needed. `[LINKED-SERVERS]`
- **Fabric SQL DB**: `unknown_requires_assessment`. The input does not say whether its SQL surface supports the Catalyst findings. `[FABRIC-TARGET]`
- **SQL VM**: `eligible`. No rule eliminates it; ranked last. `[MANAGEMENT-MODEL]`
- **AVS**: `excluded_by_preference`. No VMware-continuity need is stated; the driver is end of support, not a data-centre exit. Technically compatible. `[MANAGEMENT-MODEL]`
- **Arc-enabled SQL MI**: `excluded_by_preference`. No Kubernetes requirement is stated. `[MANAGEMENT-MODEL]`
- **SQL container**: `excluded_by_preference`. A customer-operated engine conflicts with managed PaaS. `[MANAGEMENT-MODEL]`
- **Arc in-place**: `excluded_by_preference`. Intent is to migrate now, not to assess or stay in place. `[ARC-IN-PLACE]`

**🛠️ Methods for Azure SQL Managed Instance** (none selected)

- **Native backup/restore**, primary: `unknown_requires_assessment`. Simplest route for two small databases (B3 step 3), so it ranks first. Held by the Blob upload path (`BACKUP-BLOB-PATH`), TDE and source sysadmin (`SOURCE-PERMISSIONS`). `P10`
- **Azure DMS offline**, primary: `unknown_requires_assessment`. Restores backups you supply from an SMB share or Blob container, so it does not depend on the Blob path. Held by source sysadmin or CONTROL SERVER and TDE. Heavier than a plain restore for two databases, so second. `P23`, `P24`
- **Log Replay Service**, primary: `unknown_requires_assessment`. Within its 2008 to 2022 range, but it adds an online cutover this outage does not need. Held by the Blob path, recovery model and log chain. `P09`
- **MI Link**, primary: `unavailable`. Source is SQL Server 2014, below the 2016 floor (`MI-LINK-VERSION`); Express is not Enterprise, Standard or Developer (`MI-LINK-HOST`). This removes the method, not the target. `P08`
- **Transactional replication**, secondary: `unavailable`. A Managed Instance subscriber needs a 2016 or later publisher (`REPL-PUBLISHER`). `P13`
- **BACPAC / SqlPackage**, secondary: `unknown_requires_assessment`. Fits a 6 MB schema-compatible database; needs an export and import test at full size. A local file imported with SqlPackage does not touch Blob. `P11`

**🚧 Blockers**

- **Azure SQL Database**: cross-database references and Service Broker, as Catalyst reports.
- **MI Link**: SQL Server 2014 is below 2016, and Express is outside the supported editions. Removes the method only.
- **Transactional replication to Managed Instance**: publisher is 2014, below 2016.

**🔎 Required evidence**

- Dependency inventory on both databases: FILESTREAM/FileTable, PolyBase kind, DTC kind, SQL CLR permission set, linked servers, SQL Agent jobs, Service Broker scope, trace flags. Use the SSMS 22 Migration Component (D2: DBA-first, Windows, few databases), which needs sysadmin on the source.
- Source sysadmin or CONTROL SERVER confirmed before any native, DMS or SSMS 22 route.
- TDE status; if enabled, the certificate installed in the target master before restore.
- HTTPS upload to Azure Blob tested with the largest backup.
- CPU, memory, IOPS, storage latency and log-rate baselines (7 days or more) before any Managed Instance tier.
- Fabric SQL surface support for the findings, if Fabric stays in play.
- Login types (SQL or Windows) and how the website authenticates.
- Managed Instance tier and feature availability in Sweden Central.
- ESU status for the instance.
- Full backup, upload and restore of both databases timed against the 1-hour window and the no-order-lost rule.

**❓ Unknowns**

- **FILESTREAM, PolyBase, DTC, SQL CLR, linked servers, SQL Agent**: not answered and not reported by Catalyst. Absence is not confirmed, so both PaaS families are held.
- **Service Broker scope**: within one instance or across instances. Cross-instance is preview on Managed Instance; the customer accepted preview.
- **Source sysadmin, Blob upload path, TDE**: not stated or not verified. Each holds a method.
- **Recovery model and log chain**: not stated. Only online DMS and Log Replay need them; the offline window does not.
- **Performance** (CPU, memory, IOPS, log rate): not measured. Catalyst sized the instance as on premises. The tier stays unknown.
- **Trace flags**: Catalyst warns about them on the instance. No rule reads them; review them in discovery.
- **Fabric surface support**: not stated.
- **Source location**: not stated. Catalyst sized it AsOnPremises, but no outcome depends on it.
- **Authentication**: not stated (17 logins in discovery).
- **Region feature availability**: Sweden Central not verified. **ESU status** and **network bandwidth**: not stated.
- **Local OS environment access** in one code file: not classified. It matters only if it needs file-system or OS control.

**✅ Assumptions**

- Intent is to migrate now to managed PaaS for the database (customer's answers).
- Offline cutover is acceptable: a planned outage of up to 1 hour on a Sunday, service back within 1 hour. No order may be lost, so the website is frozen before the final backup.
- Preview is accepted, so cross-instance Service Broker on Managed Instance is not refused for preview.
- Azure Catalyst is the chosen migration platform. Its orchestration is not in the skill's control-plane vocabulary, so its fit is not rated.
- The website (ASP.NET MVC 5 on .NET Framework 4.7.2) is outside the eight SQL target families and is not assessed. Only the databases are.
- Catalyst's findings are read as reported. An item Catalyst does not report is not treated as confirmed absent.
- Size class uses the measured 6 MB per database, not a sizing assessment.

**⚠️ Largest risk**

Managed Instance is the only managed-PaaS route left, and it rests on a dependency inventory nobody has run. If discovery finds FILESTREAM, DTC to a non-SQL database or unsafe CLR assemblies, the managed-PaaS requirement cannot be met as stated, and only the VM remains.

**➡️ Next actions**

1. Run dependency discovery on both databases with the SSMS 22 Migration Component, or a read-only inventory if sysadmin is not granted.
2. Confirm TDE status, source sysadmin, the Blob upload test and the Managed Instance tier baseline.
3. Re-run this recommendation with those answers. If Managed Instance clears, choose between native backup/restore (P10) and offline DMS (P23), and hand the chosen path to the prerequisite-plan skill.

**💰 Cost view**

Cost levers only, no estimate: Azure Hybrid Benefit applies to Managed Instance or VM only once the Software Assurance position is known. SQL Server 2014 ESU runs to 13 July 2027; on premises it requires an Azure Arc connection, and this instance's ESU status is unknown.

**🔌 Ancillary / remediations**

- The website's Web.config holds a connection string without a configuration builder (Step 2). Update it at cutover, or adopt a builder.
- No SSIS, SSRS or SSAS estate is reported.

**🔗 Evidence links**

- [MI Link feature overview](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/managed-instance-link-feature-overview): floors (SQL Server 2016+, Enterprise, Standard or Developer)
- [Native restore to Managed Instance](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/restore-sample-database-quickstart): TDE certificate first
- [DMS overview](https://learn.microsoft.com/en-us/azure/dms/dms-overview): offline and online; SQL Server 2008+
- [Log Replay Service](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/log-replay-service-migrate): 2008 to 2022; 30-day window
- [Transactional replication to Managed Instance](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/replication-transactional-overview): publisher 2016+
- [BACPAC import](https://learn.microsoft.com/en-us/azure/azure-sql/database/database-import)
- Caveat: knowledge base v3.15 is bundled and was not checked live. Cross-instance Service Broker on Managed Instance is in public preview.

This assessment used knowledge base v3.15. To check for a newer release: apm outdated
