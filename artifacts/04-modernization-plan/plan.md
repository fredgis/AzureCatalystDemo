# Modernization Plan: ContosoOrders to Azure App Service with Azure SQL Managed Instance

**Project**: ContosoOrders

---

## Technical Framework

- **Language**: C# (.NET Framework 4.7.2)
- **Framework**: ASP.NET MVC 5 (kept on .NET Framework 4.7.2 in this wave)
- **Build Tool**: MSBuild
- **Database**: SQL Server (SQL login and password in Web.config), with a cross-database view and Service Broker
- **Key Dependencies**: System.Data.SqlClient, ADO.NET (App_Code/OrdersRepository.cs)

---

## Overview

> This migration moves ContosoOrders to Azure App Service (Windows) and its database to Azure SQL Managed Instance. The application currently connects to SQL Server with a SQL login and a password stored in Web.config. The target instance fgicat-sqlmi-pl7gxq accepts Microsoft Entra authentication only. The new architecture will:
>
> - Authenticate to the database with the App Service managed identity, so no password is stored.
> - Receive the ContosoOrders connection string from App Service at runtime, so the repository holds no secret.
> - Keep the existing pages and the /Home/Health endpoint, so the demo keeps working.
>
> The migration keeps the framework on .NET Framework 4.7.2 and uses the existing Azure resources. Infrastructure is not created or changed. Azure SQL Database was not chosen because the cross-database view and Service Broker block it as the code stands.

---

## Migration Impact Summary

| Application | Original Service | New Azure Service | Authentication | Comments |
|-------------|------------------|-------------------|----------------|----------|
| ContosoOrders | SQL Server (SQL login) | Azure SQL Managed Instance | Managed identity (Entra) | fgicat-sqlmi-pl7gxq, existing |
| ContosoOrders | IIS web host | Azure App Service (Windows) | System-assigned managed identity | Existing App Service |

---

## Open Questions & Questionnaire

- [x] Q: Should the plan include environment/infrastructure provisioning? → A: No. Use the existing externally managed Azure resources (Custom). Infrastructure is not created or changed.
- [x] Q: Should the plan include integration testing? → A: Yes, Real mode against the existing environment (inferred from the provided environment).
- [x] Q: Should the plan include security/CVE remediation? → A: Yes (default).
- [x] Q: Which Azure deployment target? → A: Azure App Service (user request, Windows).
- [x] Q: Should the plan include containerization? → A: No. App Service on Windows does not need a Dockerfile (inferred).
- [x] Q: Should the framework be upgraded? → A: No. Keep ASP.NET MVC 5 on .NET Framework 4.7.2, so no upgrade task (inferred from the user request).
- [ ] Provide the Azure subscription ID and resource group (or resource IDs) of the existing App Service and SQL Managed Instance, for the integration tests. Record them in `./infra/infra-config.md`.

---

## Security Compliance

Scan all project dependencies for known CVEs and remediate any vulnerabilities before deployment. Task `003-security-cve-remediation` uses the builtin skill `validate-cves-and-fix`.

---

## Task Summary

| Order | Task ID | Type | Purpose |
|-------|---------|------|---------|
| 1 | 000-setup-baseline | setupBaseline | Freeze the current behavior as the test baseline |
| 2 | 001-transform-sql-managed-identity | transform | Switch to managed identity on SQL MI; remove the password |
| 3 | 002-integrationTest | integrationTest | Verify pages, /Home/Health, and the database on SQL MI |
| 4 | 003-security-cve-remediation | security | Remediate known CVEs in dependencies |
| 5 | 004-deployment-appservice | deployment | Deploy to the existing App Service (Windows) |

Details are in `.metadata/tasks.json`.
