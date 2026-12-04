# Recommendation card: SQL Server 2014 Express estate, 2 databases

> **Shortlist: no single target yet**
> **Azure SQL Managed Instance or Azure SQL Database** · status **shortlist** · confidence **low**
> KB **v3.15** (bundled) · rules **v3.15** · commit n/a · evaluated **2026-12-04T18:26:52Z**

No target can be primary yet. Both PaaS targets depend on a dependency inventory nobody has run, and an `unknown_requires_assessment` target can never be primary (A1, invariant 1). Error Handling asks for `provisional` when a decision input is unknown, but a provisional card must name an eligible target, so this card returns the shortlist and the evidence that would settle it.

## Normalised profile (from the input only)

| Field | Value | Source |
|---|---|---|
| Scope | 2 user databases, 6 MB each (`FEW_DATABASES`) | Step 1 (discovery) |
| Source | SQL Server 2014 Express on Windows Server 2019 (`SQL2014`, `EXPRESS`, `WINDOWS_SERVER_2012_OR_LATER`) | Step 1 |
| Source location | `UNKNOWN`: not stated | Not in input |
| Intent / driver | `MIGRATE_NOW` / `EOS_ESU` (end of support since July 2024) | Customer |
| Management model | `MANAGED_PAAS` ("no server to manage") | Customer |
| Downtime | `OFFLINE`: planned outage of up to 1 hour on a Sunday | Customer |
| RPO / RTO | No order lost (site frozen before last backup) / back in service within 1 hour | Customer |
| Region / compliance / preview | Sweden Central / `STANDARD_COMMERCIAL` / preview accepted | Customer |
| Feature dependencies | `UNKNOWN`: linked servers, SQL Agent, CLR, cross-database, Service Broker, FILESTREAM, DTC, PolyBase not measured | Step 1, "not measured" list |
| Also unknown | TDE, recovery model, log chain, Blob HTTPS path, source rights, authentication, bandwidth, performance | Not in input |

## Phase A eligibility

| Target | Status | Rule | Reason |
|---|---|---|---|
| SQL Server on Azure VM | eligible | `MANAGEMENT-MODEL` | No rule eliminates it. It contradicts the managed-PaaS model, so it is ranked last and not recommended. |
| Azure VMware Solution | excluded_by_preference | `MANAGEMENT-MODEL` | Managed PaaS is stated and the driver is end of support, not a VMware exit. Technically compatible. |
| Azure SQL Managed Instance | unknown_requires_assessment | `DEPENDENCY-INVENTORY` | Dependencies not measured; CLR permission set unknown. Express removes MI Link only. |
| Azure SQL Database | unknown_requires_assessment | `DEPENDENCY-INVENTORY` | Same unmeasured dependencies. Linked servers, cross-database queries and CLR block it if present. |
| SQL database in Fabric | unknown_requires_assessment | `FABRIC-TARGET` | Driver is not analytics, so Fabric ranks below SQL Database, not eliminated. Surface unchecked. |
| Arc-enabled SQL MI | excluded_by_preference | `MANAGEMENT-MODEL` | Managed PaaS stated; no Kubernetes engine selected. Technically available. |
| SQL Server in a container | excluded_by_preference | `MANAGEMENT-MODEL` | Customer-operated HA, patching and backup conflict with the stated model. Technically available. |
| SQL Server enabled by Azure Arc (in place) | excluded_by_preference | `ARC-IN-PLACE` | Intent is to migrate now. |

## Shortlist and what separates it

- **Azure SQL Managed Instance**: matches managed PaaS and keeps instance features if found. Separated by the dependency inventory and CLR permission set (a third-party linked server, FILESTREAM, heterogeneous DTC or external PolyBase refuses it).
- **Azure SQL Database**: matches managed PaaS for a database-scoped workload. Separated by any instance-level dependency (linked servers, cross-database queries between the two databases, CLR, FILESTREAM, DTC, Service Broker).

Phase B ranks only eligible targets. SQL Server on Azure VM is eligible but contradicts `MANAGED_PAAS`, so it is the fallback only if both PaaS targets are refused, and it needs the customer's sign-off.

## Methods (none passes its gate)

**Azure SQL Managed Instance**
- Offline DMS (P23), primary: `unknown_requires_assessment`. Source sysadmin or CONTROL SERVER not stated.
- Native backup/restore (P10), primary: `unknown_requires_assessment`. Blob path unverified; TDE unknown.
- Log Replay Service (P09), primary: `unknown_requires_assessment`. Blob path, recovery model and log chain unverified. Version 2014 is in range.
- Online DMS (P24), primary: `unknown_requires_assessment`. Not needed, since an outage is accepted; needs FULL and an unbroken chain.
- BACPAC / SqlPackage (P11), secondary: `unknown_requires_assessment`. Schema and dependencies unknown.
- MI Link (P08), primary: `unavailable`. Express edition (`MI-LINK-HOST`).
- Transactional replication (P13), secondary: `unavailable`. Publisher is 2014; 2016 or later required (`REPL-PUBLISHER`).

**Azure SQL Database**
- Offline DMS (P12), primary: `unknown_requires_assessment`. Source rights unknown.
- BACPAC / SqlPackage (P11), secondary: `unknown_requires_assessment`.
- Transactional replication (P13), secondary: `unavailable`. Publisher is 2014 (`REPL-PUBLISHER`).

Every method must finish inside the 1-hour window. None has been timed. The 12 MB total is small, but the rules forbid estimating cutover from size.

## Blockers

- **MI Link**: Express is outside Enterprise, Standard and Developer (`MI-LINK-HOST`). Removes MI Link only.
- **Transactional replication**: publisher must be 2016 or later; the source is 2014 (`REPL-PUBLISHER`). Removes replication to both PaaS targets.

## Unknowns and the evidence that settles them

1. **Feature dependencies** (linked servers, SQL Agent, CLR, cross-database, Service Broker, FILESTREAM, DTC, PolyBase, SSIS/SSRS/SSAS) → dependency discovery on both databases (`DEPENDENCY-INVENTORY`).
2. **CLR permission set** → inventory assemblies and permission sets; SAFE is unverified until signed or hash-trusted (`CLR-PERMISSION`).
3. **Source location, network path, bandwidth** → confirm.
4. **Source sysadmin or CONTROL SERVER** → confirm before DMS (`SOURCE-PERMISSIONS`).
5. **TDE** → confirm status and certificate.
6. **Blob HTTPS path** → test a real upload (`BACKUP-BLOB-PATH`).
7. **Recovery model and log chain** → confirm if an online method is wanted (`DMS-MODE`).
8. **Performance and tier drivers** → capture baselines before any tier (`MI-TIER`, `SQLDB-TIER`).
9. **Authentication and login types** → confirm.
10. **RPO and RTO** → time a full backup, upload and restore of both databases against the 1-hour window.

## Assumptions

- Both user databases are in scope; the input lists both but does not say whether both migrate.
- Size class comes from the measured 6 MB per database, not a sizing assessment.
- Downtime OFFLINE comes from the accepted planned outage.
- Step 2 code findings are application-level and map to no SQL Server gate, so none was used.
- The website (ASP.NET MVC 5 on .NET Framework 4.7.2) is outside this SQL Server matrix and not assessed.
- No assessment has run, so no measured evidence was used.

## Largest risk

Both PaaS targets rest on a dependency inventory nobody has run: one linked server, cross-database query or CLR assembly refuses SQL Database, and the only eligible target left, SQL Server on Azure VM, contradicts the managed-PaaS answer.

## Next actions

1. Run the Azure Catalyst SQL assessment and dependency discovery on both databases; neither has run.
2. Re-run this recommendation on those results.
3. Once source rights, the Blob path and TDE are confirmed, hand offline DMS (P23 or P12) or native backup/restore (P10) to the prerequisite-plan skill.
4. Keep SQL Server on Azure VM as fallback only if both PaaS targets are refused, with the customer's sign-off.

## Evidence links

- [DMS overview](https://learn.microsoft.com/en-us/azure/dms/dms-overview): offline and online scope
- [MI Link preparation](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/managed-instance-link-preparation): prerequisites, including edition
- [Log Replay Service](https://learn.microsoft.com/en-us/azure/azure-sql/managed-instance/log-replay-service-migrate): 2008 to 2022 range and 30-day window. Microsoft pages disagree on the ceiling; the narrower range is used.
- [Backup to URL](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/sql-server-backup-to-url): version floors
- [Replication to SQL Database](https://learn.microsoft.com/en-us/azure/azure-sql/database/replication-to-sql-database): publisher floor

This assessment used knowledge base v3.15. To check for a newer release: apm outdated
