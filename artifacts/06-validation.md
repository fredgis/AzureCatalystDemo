# Post-migration data validation report

- Source: SQL Server 2014 (CONTOSO-SQL14), Windows authentication
- Target: Azure SQL Managed Instance `fgicat-sqlmi-pl7gxq`, Microsoft Entra authentication
- Validation profile: RowCount
- Validation window: single snapshot at 2026-12-05T13:59:18Z (start and finish not recorded separately)
- Overall status: Fail
- Comparison mode: Quiesced (source frozen since 2026-12-05T13:46:33Z)
- Migration cutoff: final full backups, ContosoOrders at 2026-12-05T13:49:07Z (LSN 73000000030400001) and ContosoArchive at 2026-12-05T13:49:08Z (LSN 45000000012800001)
- Source unchanged during validation: Not fully proven (frozen per freeze record; only one source capture)
- Target unchanged during validation: Not fully proven (target writable by the website since cutover at 13:55:20Z; only one target capture)

| Validation scenario | Status | Passed | Inconclusive | Failed | In progress | Notes |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Object inventory | Pass | 5 | 0 | 0 | 0 | 2 databases, 5 tables; no missing or extra tables on target |
| Schema definitions | Not run | - | - | - | - | RowCount profile |
| Exact row counts | Fail | 0 | 0 | 5 | 0 | All 5 counts equal in one capture each side; required second pass not captured |
| Critical data content | Not run | - | - | - | - | RowCount profile |
| Change detection | Fail | 0 | 0 | 5 | 0 | Changes during the window cannot be detected without a second pass |

## Exact row counts (source vs target)

| Database | Table | Source (CONTOSO-SQL14) | Target (SQL MI) | Match |
| --- | --- | ---: | ---: | --- |
| ContosoOrders | dbo.Customers | 200 | 200 | Yes |
| ContosoOrders | dbo.OrderLines | 10,287 | 10,287 | Yes |
| ContosoOrders | dbo.Orders | 5,287 | 5,287 | Yes |
| ContosoOrders | dbo.Products | 40 | 40 | Yes |
| ContosoArchive | dbo.ArchivedOrders | 8,000 | 8,000 | Yes |
| **Total** | **5 tables** | **23,814** | **23,814** | **Yes** |

Per-database totals: ContosoOrders 15,814; ContosoArchive 8,000.

## Backup LSN cutoff

| Database | Backup file | First LSN | Last LSN (cutoff) | Finished (UTC) | Backup user-table rows | Backup verified |
| --- | --- | --- | --- | --- | ---: | --- |
| ContosoOrders | ContosoOrders_full_20261205134906.bak | 73000000027200037 | 73000000030400001 | 2026-12-05 13:49:07 | 15,814 | Yes (checksums) |
| ContosoArchive | ContosoArchive_full_20261205134906.bak | 45000000009600037 | 45000000012800001 | 2026-12-05 13:49:08 | 8,000 | Yes (checksums) |

## Quiesced consistency note

- The freeze record (13:46:33Z) shows the maintenance page on, the activity task disabled, and 0 user sessions. The final backups (13:49:07Z and 13:49:08Z) were taken after the freeze, so the LSN cutoff is the migration boundary.
- Backup row totals (15,814 and 8,000) equal the source snapshot totals, which supports the source counts matching the cutoff state. The source quiesce was not re-measured at snapshot time.
- The target is not quiesced. The website has read, write, and execute rights on ContosoOrders since cutover (13:55:20Z). The counts match at 13:59:18Z, but the single capture cannot show that the target stayed unchanged afterward.

## Timestamp note

- `comparison.migratedAt` (13:50:28Z) is earlier than the restore online times (ContosoOrders 13:52:05Z, ContosoArchive 13:52:07Z). Reconcile before sign-off. This does not change the counts.

## Private-network collection note

- SQL Server 2014 and SQL MI are both private-only. The RowCount queries ran inside CONTOSO-SQL14 during the before step: Windows authentication on the source, Microsoft Entra token on SQL MI.
- This PC has no direct SQL route. No connections were made from here and no credentials were used. This report is built only from the saved artifacts.
- Only one snapshot was saved. No pass A/B values or raw query output files were supplied.

## Failed objects

| # | Scenario | Object | Status | Reason |
| ---: | --- | --- | --- | --- |
| 1 | Exact row counts | ContosoOrders (database, 4 tables) | Fail | Required second bracketed pass (source and target) not captured. Counts match in one capture (15,814 rows). |
| 2 | Exact row counts | ContosoArchive (database, 1 table) | Fail | Same reason. Counts match in one capture (8,000 rows). |
| 3 | Change detection | ContosoOrders (database) | Fail | Target writable since cutover; no second pass to detect change in the window. |
| 4 | Change detection | ContosoArchive (database) | Fail | Same reason. |

## To reach Passed

Run the same read-only RowCount queries inside CONTOSO-SQL14 as a second source and target pass. If all 5 tables still match, the verdict becomes Passed.

---

- Overall verdict: **Failed**. All counts match, but the required second pass is missing.
- Tables and rows matched: 5 of 5 tables, 23,814 of 23,814 rows (single capture).
- Sign-off: **No**. Capture pass B, and resolve the freeze record's go verdict (`unknown_requires_assessment`) and the migratedAt timestamp.
