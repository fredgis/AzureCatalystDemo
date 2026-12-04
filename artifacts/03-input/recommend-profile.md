# Contoso Orders: input of recommend-migration-path

Built by `scripts/build-input.ps1` at 2026-12-04T19:09:11Z from the outputs of steps 1 and 2 and from the customer's answers, nothing else. Each part says where it comes from; what nobody measured is listed at the end.

## Step 1: discovered by Azure Catalyst (project contoso-catalyst, read at 2026-12-04T19:09:11Z)

- Server CONTOSO-SQL14: Windows Server 2019 Server Datacenter (10.0.17763), 2 cores, 3.9 GB of memory.
- SQL Server instance MSSQLSERVER on CONTOSO-SQL14: version SQL Server 2014 (build 12.3.6024.0), Express Edition (64-bit). Support status: OutOfSupport, extended security updates: Unknown. 2 user databases, 12 MB of user data, 17 logins, 2 logical CPUs, max server memory not capped (default setting), clustered: false, high availability: false.
- Databases: `ContosoOrders` (6 MB, compatibility level 120, Online); `ContosoArchive` (6 MB, compatibility level 120, Online).
- Websites on IIS: Default Web Site (.NET 4.7.03190); ContosoOrders (.NET 4.7.03190).

## Step 1: assessed by Azure Catalyst (Azure SQL assessment `contoso-orders-sql-sql`, sized AsOnPremises, confidence 100%, updated 2026-12-04 19:02 UTC)

- Instance `MSSQLSERVER` (Catalyst recommends Azure SQL Managed Instance for the PaaSPreferred and PaaSCentric strategies): Azure SQL Database: ConditionallySuitable (Warning: TraceFlags). Azure SQL Managed Instance: Suitable (Warning: TraceFlags). SQL Server on Azure VM: Suitable.
- Database `ContosoArchive` (Catalyst recommends Azure SQL Managed Instance for the PaaSPreferred and PaaSCentric strategies): Azure SQL Database: ConditionallySuitable (Issue: ServiceBroker). Azure SQL Managed Instance: Suitable.
- Database `ContosoOrders` (Catalyst recommends Azure SQL Managed Instance for the PaaSPreferred and PaaSCentric strategies): Azure SQL Database: ConditionallySuitable (Issue: ServiceBroker; Issue: CrossDatabaseReferences). Azure SQL Managed Instance: Suitable.

## Step 2: found by the Modernize CLI in the code (analysis of 2026-12-04 18:24 UTC, `artifacts/02-code-insights/repos/contoso-orders/report.json`)

- Application ContosoOrders: C#, .NET Framework 4.7.2, built with MSBuild.
- SQL database connection detected (potential, 1 occurrence): `ContosoOrders\Web.config`.
- Local OS environment access detected (potential, 1 occurrence): `ContosoOrders\App_Code\OrdersRepository.cs`.
- Synchronous API usage detected (optional, 8 occurrences): `ContosoOrders\App_Code\OrdersRepository.cs`.
- Static content detected (optional, 1 occurrence): `ContosoOrders\ContosoOrders.csproj`.
- Connection strings without configuration builders detected (optional, 1 occurrence): `ContosoOrders\Web.config`.

## Answered by the customer (Contoso IT manager, played by the presenter)

- **Why now**: SQL Server 2014 is out of support since July 2024.
- **Migration platform**: We migrate with Azure Catalyst: its waves orchestrate the migration of the databases and the switch-over.
- **Target**: Managed PaaS for the database and the website: no server to manage.
- **Region**: An EU region: Sweden Central.
- **Downtime**: A planned outage of up to 1 hour on a Sunday is accepted: an offline migration is fine.
- **RPO and RTO**: No order may be lost: the website is frozen before the last backup. Back in service within 1 hour.
- **Preview features**: Accepted for this project.
- **Compliance**: Standard commercial.
- **Website scope**: Keep ASP.NET MVC 5 on .NET Framework 4.7.2 in this wave: no framework upgrade.
- **Switch-over owner**: The migration lead, the presenter, decides the go and runs the switch-over.

## Not measured by the steps before

- Recovery model, encryption (TDE), CLR, SQL Agent jobs, linked servers, Service Broker and cross-database dependencies: only what the Catalyst SQL assessment above reports as an issue or a warning.
- Performance (CPU, memory, IOPS, log rate): the Catalyst SQL assessment above is sized as on premises, not on performance data.
- The authentication of the website to SQL Server (SQL login or Windows): the code analysis sees a connection string in Web.config, not its content.
