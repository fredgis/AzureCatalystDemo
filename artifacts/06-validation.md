# Post-migration data validation report

- **Verdict: Failed**
- Source: CONTOSO-SQL14, SQL Server 2014, Windows authentication. Databases: ContosoOrders, ContosoArchive.
- Target: Azure SQL Managed Instance `fgicat-sqlmi-pl7gxq`, Microsoft Entra authentication. Databases mapped 1:1 (ContosoOrders, ContosoArchive).
- Validation profile: RowCount (exact table inventory and row counts only)
- Validation window: start not recorded; snapshot `checkedAt` 2026-12-04T22:21:14Z (UTC)
- Overall status: Fail
- Comparison mode: Quiesced. Source frozen at 2026-12-04T21:28:20Z (maintenance page on, activity task disabled, 0 user sessions).
- Migration cutoff:
  - ContosoOrders: `ContosoOrders_full_20261204212935.bak`, finished 2026-12-04T21:29:36Z, last LSN `69000000030400001`
  - ContosoArchive: `ContosoArchive_full_20261204212935.bak`, finished 2026-12-04T21:29:37Z, last LSN `44000000007200001`
- Source unchanged during validation: Not fully proven (single snapshot; source counts match the backup-time row totals)
- Target unchanged during validation: Not fully proven (no pass B recorded; target differs from the cutoff reference)

## Validation scenarios

| Validation scenario | Status | Passed | Inconclusive | Failed | In progress | Notes |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Object inventory | Pass | 5 | 0 | 0 | 0 | 4/4 ContosoOrders and 1/1 ContosoArchive tables present; no missing or extra tables |
| Schema definitions | Not run | - | - | - | - | RowCount profile |
| Exact row counts | Fail | 3 | 0 | 2 | 0 | Orders and OrderLines exceed the frozen source by 2 rows each |
| Critical data content | Not run | - | - | - | - | RowCount profile |
| Change detection | Inconclusive | - | 1 | - | - | No pass B; target change window not proven |

## Database results

| Database | Result | Tables | Source rows | Target rows | Notes |
| --- | --- | ---: | ---: | ---: | --- |
| ContosoOrders | Fail | 4 | 15,726 | 15,730 | Orders and OrderLines differ |
| ContosoArchive | Pass | 1 | 8,000 | 8,000 | Pass with limitation: single snapshot |

Total: 5 tables, 23,726 source rows, 23,730 target rows.

## Exact row counts

| Object | Source (frozen) | Target | Difference | Status | Reason |
| --- | ---: | ---: | ---: | --- | --- |
| ContosoOrders.dbo.Customers | 200 | 200 | 0 | Pass | |
| ContosoOrders.dbo.Products | 40 | 40 | 0 | Pass | |
| ContosoOrders.dbo.Orders | 5,243 | 5,245 | +2 | Fail | Target exceeds frozen source |
| ContosoOrders.dbo.OrderLines | 10,243 | 10,245 | +2 | Fail | Target exceeds frozen source |
| ContosoArchive.dbo.ArchivedOrders | 8,000 | 8,000 | 0 | Pass | |

Source pass A/B and target pass A/B were not recorded; each side has one count per table.

## Failed objects

| # | Scenario | Object | Status | Reason |
| ---: | --- | --- | --- | --- |
| 1 | Exact row counts | ContosoOrders.dbo.Orders | Fail | Target 5,245 vs frozen source 5,243 (+2). Proven mismatch against the quiesced reference. |
| 2 | Exact row counts | ContosoOrders.dbo.OrderLines | Fail | Target 10,245 vs frozen source 10,243 (+2). Proven mismatch against the quiesced reference. |

## Backup LSN cutoff evidence

- Backup (`05-backup.json`): both databases verified with checksums. ContosoOrders LSN range `69000000027200037` to `69000000030400001`. ContosoArchive LSN range `44000000004000037` to `44000000007200001`.
- Backup-time user-table row totals: ContosoOrders 15,726 and ContosoArchive 8,000. These equal the validation source counts, which corroborates that the source was frozen at the cutoff LSN.
- Restore (`05-restore.json`): both databases online on the SQL MI from the same backup files (ContosoOrders 21:57:17Z, ContosoArchive 21:57:19Z UTC).
- Cutover (`05-cutover.json`): 2026-12-04T22:06:23Z. The website identity has read/write/execute on ContosoOrders and read on ContosoArchive. The website reports healthy and online against the SQL MI.

## Quiesced consistency note

The source was frozen before the backup and matches the backup totals, so the reference is valid. The target went live at 22:06:23Z, and the snapshot was taken at 22:21:14Z. The target therefore reflects post-cutover activity.

The +2 rows in Orders and OrderLines are consistent with two orders written by the live website after cutover, each with one order line. This is a hypothesis: the artifacts contain no row timestamps or key values, so it is not proven. Under the quiesced rules, the mismatch stays a Fail until the rows are explained and an approver records an exception.

ContosoArchive is read-only to the website, so no equivalent application writes are expected there. Its count matches.

## Private-network collection note

SQL Server 2014 (CONTOSO-SQL14) and the SQL MI are private-only. The RowCount queries ran inside CONTOSO-SQL14, using Windows authentication on the source and a Microsoft Entra token on the SQL MI. The results were saved to `artifacts/06-validation-script.json`.

This session did not open SQL connections from this PC, did not run `sqlcmd`, and did not re-execute any query. This report is compiled from the recorded artifacts. No credentials or tokens were handled.

## Limitations

- RowCount profile only. Row content and full schema equality were not validated. Equal counts do not prove equal content.
- Single snapshot per side. Pass A/B bracketing was not recorded, so stability within the validation window is not proven.
- Validation window start is not recorded.
- `05-freeze.json` records the prerequisite verdict as `unknown_requires_assessment`, with the go decision as a human presenter decision. That decision is not in the artifacts.

## Recommended next steps

1. In CONTOSO-SQL14, check the target `dbo.Orders` and `dbo.OrderLines` for rows beyond the source maximum key or created after 2026-12-04T22:06:23Z.
2. If the rows are confirmed as post-cutover application writes, have an approver record a time-bounded exception in the migration handoff. Or re-run the counts with pass A/B bracketing against a cutoff reference.
3. Re-validate. Status changes only with new evidence.

## Sign-off

Not signed off. The wave can be signed off only after the ContosoOrders mismatch is explained and approved, or the counts re-match.
