# Cutover runbook

In short: what the business accepts, how success is checked, and how to go back. This page holds the sign-offs that the prerequisite plan asks for (COM-008, COM-010, COM-011, COM-012).

## Acceptance criteria (COM-008)

| Item | Value |
|---|---|
| Downtime | Planned offline window, up to 1 hour, on a Sunday |
| RPO | 0: the source is frozen before the final backup, so no write is lost |
| RTO | 1 hour: the website is back, on Azure or on the old server after a rollback |
| Freeze | `demo.ps1 -Phase Freeze`: maintenance page, background activity stopped, no user session on the databases |
| Go / no-go | The migration lead (the presenter), on the "ready" verdict of the prerequisite plan |
| Sign-off | Presenter, recorded in the Catalyst wave approval step |

## Validation plan (COM-010)

| Check | How | Pass when |
|---|---|---|
| Tables and row counts, both databases | `validate-post-migration-data` skill, RowCount profile | Same tables, same counts |
| Cross-database view | Customer history page on the new website | Current and archived orders shown |
| Website sign-in and identity | Open the new website, sign in with a tenant account | The page shows App Service and Azure SQL Managed Instance |
| No password left | `Web.config` of the deployed website | No SQL login, no password |

## Rollback (COM-011)

- **Last reversible point**: before the website switches to Azure, the old server is untouched, only frozen.
- **Decision deadline**: 30 minutes into the window. If the restore or the validation is not green by then, roll back.
- **How**: `demo.ps1 -Phase Reset`. The old website comes back online with its SQL login on SQL Server 2014. SQL Server 2014 cannot use the managed identity, so the rollback keeps the old code on the old server. The new website goes back to "coming soon", and the migrated databases are deleted from SQL MI.
- **Source retention**: the old server is kept, stopped, for 30 days after a successful cutover.

## Evidence register (COM-012)

| Where | What |
|---|---|
| `artifacts/03-prerequisite-plan.md` | The plan, its verdict and its open items |
| `artifacts/03-evidence/` | Technical evidence collected by `demo.ps1 -Phase Prepare` |
| `artifacts/05-*.json` | Freeze, backup, restore and cutover evidence of the run |
| `artifacts/06-validation.md` | Report of the validation skill |
| This page | Business sign-offs and rollback |
