# Data validation (rehearsal check)

In short: **Passed**. Same user tables and same row counts on SQL Server 2014 and Azure SQL Managed Instance, checked on 2026-12-04 11:53 UTC.

This is the script check of a rehearsal, with the default `RowCount` profile of the `validate-post-migration-data` skill. In the demo, the skill itself runs on the customer server (docs/02-demo-flow.md, step 6), and its report replaces this file.

| Database | Table | SQL Server 2014 | SQL MI | Result |
|---|---|---:|---:|---|
| ContosoOrders | dbo.Customers | 200 | 200 | same |
| ContosoOrders | dbo.OrderLines | 10,053 | 10,053 | same |
| ContosoOrders | dbo.Orders | 5,053 | 5,053 | same |
| ContosoOrders | dbo.Products | 40 | 40 | same |
| ContosoArchive | dbo.ArchivedOrders | 8,000 | 8,000 | same |

Comparison: quiesced, the source is frozen since the Freeze step. Final backups: ContosoOrders LSN 52000000018400001, ContosoArchive LSN 41000000044800001.
