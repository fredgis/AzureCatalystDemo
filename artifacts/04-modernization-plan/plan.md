# Modernization Plan: Migrate ContosoOrders to Azure App Service and Azure SQL Managed Instance

**Project**: ContosoOrders

---

## Technical Framework

- **Language**: C#
- **Framework**: ASP.NET MVC 5 on .NET Framework 4.7.2 (kept in this wave)
- **Build Tool**: MSBuild
- **Database**: SQL Server (2014 era) accessed with ADO.NET and a SQL login in Web.config
- **Key Dependencies**: System.Data.SqlClient, ASP.NET MVC 5

---

## Overview

> This migration moves the ContosoOrders web application to Azure App Service (Windows) and its database to Azure SQL Managed Instance. The application currently runs on IIS and connects to SQL Server with a SQL login whose password is stored in Web.config. The target architecture will:
>
> - Run the website on the existing Azure App Service (Windows), so it is hosted on managed Azure infrastructure.
> - Connect to the existing Azure SQL Managed Instance (fgicat-sqlmi-pl7gxq) with the App Service system-assigned managed identity, so no password is stored in the repository or configuration.
> - Keep the application behavior unchanged: existing pages, cross-database queries (ContosoArchive) and the /Home/Health JSON endpoint keep working.
>
> The migration keeps ASP.NET MVC 5 on .NET Framework 4.7.2 (no framework upgrade). The Azure resources already exist and are not created or changed by this plan. The work follows three steps: migrate data access to managed identity, remediate dependency CVEs, then deploy to the existing App Service.

---

## Migration Impact Summary

| Application | Original Service | New Azure Service | Authentication | Comments |
|-------------|------------------|-------------------|----------------|----------|
| ContosoOrders | IIS with SQL Server (SQL login) | Azure App Service (Windows) | System-assigned managed identity | Existing App Service |
| ContosoOrders | SQL Server SQL login (contoso_app) | Azure SQL Managed Instance (fgicat-sqlmi-pl7gxq) | Microsoft Entra only, managed identity | Existing instance, Entra-only auth |

---

## Open Questions & Questionnaire

- [x] Q: Target Azure database? → A: Azure SQL Managed Instance (Azure SQL Database is not suitable: cross-database view and Service Broker).
- [x] Q: Authentication method? → A: System-assigned managed identity, Authentication=Active Directory Managed Identity, no password.
- [x] Q: Framework upgrade in this wave? → A: No. Keep ASP.NET MVC 5 on .NET Framework 4.7.2.
- [x] Q: Infrastructure changes? → A: None. Azure resources already exist.
- [x] Q: Deployment target? → A: Azure App Service (Windows), existing resource.
- [ ] Integration testing: not requested, so no integration test task is included. The clarification step could not run because the ask_user tool is not available. Default applied: skip.
