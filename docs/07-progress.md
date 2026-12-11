# Progress

In short: what is built and tested, what is left, and the open risks. Updated at each working session.

Last update: December 4, 2026.

## Built and tested

| Part | State | How it was checked |
|---|---|---|
| Resource group, providers | Done | `Bootstrap` phase |
| Networks, private storage, App Service with Entra sign-in, Bastion Developer | Done | `Infra` phase, run several times: no change on re-run |
| SQL Managed Instance (free offer, Microsoft Entra only) | Done | Ready after 2 hours: 1 h 58 for the virtual cluster (first instance in its subnet), then a few minutes for the instance |
| Customer server: SQL Server 2014, IIS, 2 databases, discovery accounts, activity, validation tools | Done | `Source` phase, re-run: every step reports `OK` |
| Original website on IIS (SQL Server 2014) | Done | `App` phase; pages render, `/Home/Health` shows SQL Server 2014 |
| Customer repository `contoso-orders` | Done | `main` reset cleanly to tag `legacy-2014` with 2014-era README; modernized code kept open in [PR #3](https://github.com/fredgis/contoso-orders/pull/3) (`modernize/to-azure`) with binding redirects and Easy Auth `AntiForgeryConfig` fix |
| Catalyst appliance software | Done | `Appliance` phase; configuration manager listens on 44368 |
| Step 1: Catalyst discovery, Azure SQL assessment and wave | Done | Guest discovery (SQL 2014 Express, `ContosoOrders`, `ContosoArchive`, IIS sites, 19 software), Azure SQL assessment `contoso-orders-sql-sql` (`Suitable` on SQL MI; `ConditionallySuitable` on SQL DB due to `CrossDatabaseReferences` and `ServiceBroker`), wave `Wave1-WavePlan_contoso-orders-sql_PaaSPreferred` (`ReadyForExecution`) |
| Step 2: Modernize CLI assessment | Done | Live run on `legacy-2014` (`artifacts/02-code-insights/`) |
| Step 3: SQL skills | Done | Live run from Catalyst assessment + code insights + customer/DBA answers: Azure SQL Managed Instance via Azure DMS (offline), `controlPlane: azure-migrate`, matching Catalyst; baseline prerequisite plan `blocked` |
| Step 4: Modernize CLI plan and execution, deployment to App Service | Done | `artifacts/04-*`; Managed Identity + 2 CVEs patched (`Pkcs` 8.0.2); deployed to App Service with Easy Auth fix |
| Step 5: Go decision, Azure DMS offline restore and cutover | Done | `Evidence` (19 of 20 verified sha256 records) -> Go decision `unknown_requires_assessment` (0 missing, 9 confirmed, 4 N/A, 8 open governance/perf items, human Go recorded) -> `Freeze` -> `Backup` -> `Restore` via **Azure DMS offline** (`ContosoDMSDemo`, `ManagedIdentity`, 2 min 13 s over private keyless storage) -> `Cutover` (website live on SQL MI, serving new orders) |
| Step 6: Post-migration data validation (`validate-post-migration-data`) | Done | Wired in Live CLI Step 6 preset; ran against private-network RowCount snapshot from `CONTOSO-SQL14`, catching the +2 live orders written on SQL MI after cutover |
| Rollback | Done | `Reset` deletes migrated DBs and DMS tracking, checks the old website answers again and keeps `07-rollback.json` (`artifacts/runs/2026-12-04_1256/`) |
| Cockpit Fluent 2 UI and sample migration report | Done | 6-step bar, Live CLI (all 3 SQL skills + Modernize CLI), 6-step Results viewer, `Tools & roles`, `Data flow`, `Buttons & actions`, and `Migration report` tab (inline Markdown + 14-page A4 PDF in `docs/report/`), checked by `check-cockpit.py` |

## Next, in order

1. **Before presenting:** run `demo.ps1 -Phase Reset` (rewinds SQL MI, DMS tracking, IIS and App Service in about 2 minutes), then `Status -Deep` to confirm "Ready for the demo".
2. **Optional:** wire Catalyst *Add code insights* if you also want "Code changes: Available" in the Catalyst portal.

## Open risks

| Risk | Impact | Fallback |
|---|---|---|
| The Key Vault created by Catalyst becomes private (tenant policy) during key generation | Key generation or appliance registration could fail | Private endpoint added by the `Appliance` phase; if the portal itself needs the vault, see with the tenant admins |
| Appliance below the recommended size (4 vCPU, 16 GB instead of 8 and 32) | Slow or failing discovery | Recreate the VM with 8 vCPU and 32 GB |
| SQL MI free offer not available | The instance becomes paid | Keep it stopped outside the demo (`demo.ps1 -Phase Stop`) |
