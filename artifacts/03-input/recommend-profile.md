# Contoso Orders: input of recommend-migration-path

Built by `scripts/build-input.ps1` at 2026-12-04T19:55:33Z from the outputs of steps 1 and 2 and from the customer's answers, nothing else. Each part says where it comes from; what nobody measured is listed at the end.

## Step 1: discovered by Azure Catalyst (project contoso-catalyst, read at 2026-12-04T19:55:33Z)

- Server CONTOSO-SQL14: Windows Server 2019 Server Datacenter (10.0.17763), 2 cores, 3.9 GB of memory.
- SQL Server instance MSSQLSERVER on CONTOSO-SQL14: version SQL Server 2014 (build 12.3.6024.0), Express Edition (64-bit). Support status: OutOfSupport, extended security updates: Unknown. 2 user databases, 12 MB of user data, 17 logins, 2 logical CPUs, max server memory not capped (default setting), clustered: false, high availability: false.
- Databases: `ContosoOrders` (6 MB, compatibility level 120, Online); `ContosoArchive` (6 MB, compatibility level 120, Online).
- Websites on IIS: Default Web Site (.NET 4.7.03190); ContosoOrders (.NET 4.7.03190).

## Step 1: assessed by Azure Catalyst (Azure SQL assessment `contoso-orders-sql-sql`, sized AsOnPremises, confidence 100%, updated 2026-12-04 19:02 UTC)

- Instance `MSSQLSERVER` (Catalyst recommends Azure SQL Managed Instance for the PaaSPreferred and PaaSCentric strategies): Azure SQL Database: ConditionallySuitable (Warning: TraceFlags). Azure SQL Managed Instance: Suitable (Warning: TraceFlags). SQL Server on Azure VM: Suitable.
- Database `ContosoArchive` (Catalyst recommends Azure SQL Managed Instance for the PaaSPreferred and PaaSCentric strategies): Azure SQL Database: ConditionallySuitable (Issue: ServiceBroker). Azure SQL Managed Instance: Suitable.
- Database `ContosoOrders` (Catalyst recommends Azure SQL Managed Instance for the PaaSPreferred and PaaSCentric strategies): Azure SQL Database: ConditionallySuitable (Issue: ServiceBroker; Issue: CrossDatabaseReferences). Azure SQL Managed Instance: Suitable.

## Step 2: found by the Modernize CLI in the code (analysis of 2026-12-04 19:19 UTC, `artifacts/02-code-insights/repos/contoso-orders/report.json`)

- Application ContosoOrders: C#, .NET Framework 4.7.2, built with MSBuild.
- SQL database connection detected (potential, 1 occurrence): `ContosoOrders\Web.config`.
- System.Data.SqlClient dependency is detected (optional, 31 occurrences): `ContosoOrders\App_Code\OrdersRepository.cs`, `ContosoOrders\Web.config`.
- Local OS environment access detected (potential, 1 occurrence): `ContosoOrders\App_Code\OrdersRepository.cs`.
- Static content detected (optional, 1 occurrence): `ContosoOrders\ContosoOrders.csproj`.
- Connection strings without configuration builders detected (optional, 1 occurrence): `ContosoOrders\Web.config`.

## Answered by the customer (Contoso IT manager and DBA (simulated customer interview for the demo))

- **Source location**: On-premises private datacenter (ON_PREM).
- **Why now**: SQL Server 2014 is out of support since July 2024 (EOS_ESU; intent: migrate now).
- **Migration platform**: We migrate with Azure Catalyst (Azure Migrate, controlPlane: azure-migrate): its migration waves orchestrate the database migration through Azure DMS (offline) rather than ad-hoc manual T-SQL restores, and coordinate the application switch-over.
- **Target**: Fully managed PaaS for the database and the website: no OS or server to manage (MANAGED_PAAS; no Kubernetes or VMware requirement).
- **Region**: An EU region: Sweden Central.
- **Downtime**: A planned outage of up to 1 hour on a Sunday is accepted: an offline migration is fine (OFFLINE).
- **RPO and RTO**: No order may be lost: the website is frozen before the last backup. Back in service within 1 hour.
- **Feature dependencies (DBA interview + Catalyst SQL assessment)**: Confirmed inventory: cross-database queries (a view in ContosoOrders reading ContosoArchive by three-part name) and Service Broker enabled by default on both databases (same-instance only, no cross-instance messaging) — both reported by Catalyst as blocking Azure SQL Database and rated Suitable on Azure SQL Managed Instance. Confirmed none of: FILESTREAM/FileTable, PolyBase, MSDTC, SQL CLR assemblies, linked servers, or SQL Agent jobs.
- **Ancillary services**: Confirmed none (NONE_CONFIRMED): no SSIS, SSRS, or SSAS.
- **Tier drivers**: Confirmed none (NONE_CONFIRMED): light workload, no low-latency write requirement, no high IOPS/log throughput, no strict SLA or zone-redundancy requirement, no read-scale replicas.
- **Network path**: Private high-bandwidth link to Azure (GOOD_BANDWIDTH; VNet peering simulating ExpressRoute/VPN).
- **Source recovery model, TDE and permissions (DBA interview)**: Both databases run in SIMPLE recovery model (no continuous log chain). Transparent Data Encryption (TDE) is not enabled (TDE_NOT_ENABLED). The migration team has sysadmin on the source SQL Server (SYSADMIN_AVAILABLE).
- **Authentication**: Mixed authentication on SQL Server 2014 (the legacy website uses a SQL login). Target policy on Azure SQL Managed Instance is Microsoft Entra authentication only (the website must switch to a managed identity).
- **Preview features**: Accepted for this project (PREVIEW_ACCEPTED).
- **Compliance**: Standard commercial (STANDARD_COMMERCIAL).
- **Website scope**: Keep ASP.NET MVC 5 on .NET Framework 4.7.2 in this wave: no framework upgrade.
- **Switch-over owner**: The migration lead, the presenter, decides the go and runs the switch-over.

## Still unmeasured at step 3 (to verify before cutover)

- Performance baseline (CPU, memory, IOPS, log rate): the Catalyst SQL assessment above is sized as on premises, not on 7-day performance data (so the target tier cannot be certified yet).
- Backup upload path to Azure Blob Storage (HTTPS reachability and transfer speed) and timed cutover rehearsal against the 1-hour window: not tested yet at step 3 (verified in the prerequisite evidence phase).
