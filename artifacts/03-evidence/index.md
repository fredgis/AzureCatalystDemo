# Evidence register

In short: the evidence for the prerequisite plan, collected by `demo.ps1 -Phase Prepare` on 2026-12-04 10:50 UTC.

| Prerequisite | Topic | Evidence | Result |
|---|---|---|---|
| P23-001 | Target instance provisioned | [p23-001-instance.json](p23-001-instance.json) | proven: Ready, GP_Gen5, 4 vCores, Entra-only True |
| COM-003 | Region, tier, capacity | [p23-001-instance.json](p23-001-instance.json) | proven: free offer, swedencentral, databases of 6.3 MB and 6 MB |
| COM-004 | Roles | [com-004-roles.json](com-004-roles.json) | proven: Directory Readers and Storage Blob Data Reader for the SQL MI identity, Entra login for the website identity |
| COM-005 | Routing, DNS, firewall | [on-premises](com-005-connectivity-onprem.json), [App Service](com-005-connectivity-appservice.json) | proven: DNS to private addresses, TCP 1433, Entra connection, SQL MI reads the backup with its identity, App Service reaches SQL MI |
| COM-006 | Encryption | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) | proven: backups not encrypted, no TDE |
| COM-007 | Baseline and change rate | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) | proven: 42 orders in the last 24 hours |
| COM-008, COM-010, COM-011, COM-012 | Acceptance, validation, rollback, register | [08-cutover-runbook.md](../../docs/08-cutover-runbook.md) | written, presenter sign-off in the wave approval |
| COM-009 | Connection strings and switch | [pull request #1](https://github.com/fredgis/contoso-orders/pull/1), [08-cutover-runbook.md](../../docs/08-cutover-runbook.md) | proven: the website uses its managed identity, no password; users in the databases are created at the cutover |
| P23-003 | Source and Azure rights | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) | proven: the migration account is sysadmin on the source |
| P23-004 | One backup set per file, storage access | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json), [com-004-roles.json](com-004-roles.json) | proven: one backup set per file, one folder per database |
| P23-006 | Microsoft.DataMigration registered | [p23-006-provider.json](p23-006-provider.json) | proven: Registered |
| COM-002, P23-002 | Catalyst assessment | Azure Catalyst | not proven yet: needs the Catalyst project and its Azure SQL assessment |
