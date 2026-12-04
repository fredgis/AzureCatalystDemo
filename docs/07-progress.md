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
| Customer repository `contoso-orders` | Done | Original code tagged `legacy-2014`; modernization merged ([PR #1](https://github.com/fredgis/contoso-orders/pull/1)); binding redirects missed by the modernization fixed after the first cutover ([PR #2](https://github.com/fredgis/contoso-orders/pull/2)) |
| Catalyst appliance software | Done | `Appliance` phase; configuration manager listens on 44368 |
| Step 2: Modernize CLI assessment | Done | `artifacts/02-code-insights/` |
| Step 3: SQL skills | In progress | First run of the real chain (4 December, 19:26): shortlist, SQL MI or SQL Database, because Catalyst had not assessed the databases yet. The morning results (SQL MI via DMS offline, from a hand-written input) are out of date. Step 3 now waits for the Catalyst Azure SQL assessment |
| Step 4: Modernize CLI plan and execution, deployment to App Service | Done | `artifacts/04-*`; website behind the "coming soon" page |
| Prerequisites on SQL MI and their evidence | Done | `Prepare` phase: Directory Readers, Entra login of the website, network tests from the customer server and from App Service. Register in `artifacts/03-evidence/index.md`: every prerequisite proven except the Catalyst assessment |
| Full migration rehearsal without Catalyst | Done | `Freeze`, `Backup`, `Restore` (Log Replay Service, managed identity, 2 minutes), `Cutover` (website on SQL MI with its managed identity), `Validation` (same tables and row counts), then `Reset` twice (second run: all `OK`). Evidence in `artifacts/runs/2026-12-04_1220/`. Second rehearsal from the cockpit buttons, about 10 minutes from Freeze to Validation: `artifacts/runs/2026-12-04_1237/` |
| Evidence register in the skill's format | Done | `Evidence` phase: 15 of 16 records verified |
| Prerequisite plan generated again with the evidence | Done | `blocked` (3 missing, 12 unknown) became `unknown_requires_assessment` (0 missing, 6 unknown, 11 confirmed, 4 not applicable). The 6 open items need Catalyst (assessment, baseline, migration identity) or the presenter's signed change request ([03-sql-skills.md](03-sql-skills.md)) |
| Rollback | Done | `Reset` checks that the old website answers again and keeps `07-rollback.json` in the run folder (third rehearsal: `artifacts/runs/2026-12-04_1256/`) |
| One-page README with before, during and after diagrams | Done | Official Azure architecture icons, exported from the cockpit to `docs/media/` |
| Cockpit, Fluent 2 redesign | Done | 6 steps, architecture tabs (during: live), prerequisite tiles, migration run. Checked by script: no overlap in the diagrams, no horizontal overflow from 1024 to 1920 pixels, WCAG AA text contrast in light and dark mode |
| Cockpit, automatic refresh | Done | Background refresh beside the actions (a button is never refused because of it), faster during a run, right after each action and when a result changes; age of the state shown next to the verdict; the page reloads itself when its code changes, keeping the view; the results window updates in place. Tested in Edge, including a cockpit server restart |
| Catalyst project, appliance key, appliance registration and discovery | Done | By script, no portal and no Bastion ([ADR 0009](adr/0009-catalyst-by-script.md)): `Catalyst` then `Appliance` phases, one device-code sign-in. Registered at 13:57 on December 4, CONTOSO-SQL14 discovered with its SQL site at 14:03. Both phases run again: all `OK` |
| Catalyst guest discovery (software inventory, SQL Server, website) | Done | December 4, 18:02: SQL Server 2014 Express (`MSSQLSERVER`), `ContosoOrders` and `ContosoArchive`, the IIS sites `ContosoOrders` and `Default Web Site`. It needed the Windows (Non-domain) credential in Azure, the guest discovery switch as the page sets it on a physical appliance (Manual) and a restart of the appliance VM ([ADR 0009](adr/0009-catalyst-by-script.md)). The input of step 3 is now built from it (`scripts/build-input.ps1 -For recommend`) |

## Next, in order

1. **Catalyst assessments, in the portal** (SQL, website, application). Step 3 requires the Azure SQL assessment and reads the latest completed one by itself; then run step 3 again (recommendation, then prerequisite plan). By script, the assessment API (`sqlAssessments`, 2024-03-03-preview) refuses the documented contract (service tiers, group types) or leaves the assessment `Invalid`: kept in the portal, as [06-preparation.md](06-preparation.md) plans it.
2. **Skills**: once Catalyst has assessed the server, add its assessment and baseline to the evidence, then run the prerequisite plan once more. The target verdict is `ready`, after the sign-off in the wave.
3. **Catalyst wave**: build it with the approval and manual steps of [02-demo-flow.md](02-demo-flow.md), rehearse, then `Reset`.
4. **Validation skill**: manual sign-ins on the customer server ([06-preparation.md](06-preparation.md)), then a rehearsal of step 6 with the skill itself.

## Open risks

| Risk | Impact | Fallback |
|---|---|---|
| The Key Vault created by Catalyst becomes private (tenant policy) during key generation | Key generation or appliance registration could fail | Private endpoint added by the `Appliance` phase; if the portal itself needs the vault, see with the tenant admins |
| Catalyst wave and DMS with a private, keyless storage account | The wave migration step could fail | No fallback within the options of step 3: the Log Replay Service (`Restore` phase) restores the backups, but the skill rules it out (FULL recovery model required). Rehearse the wave early; if DMS cannot read the storage, change the storage access, or say on stage that the method changes |
| Appliance below the recommended size (4 vCPU, 16 GB instead of 8 and 32) | Slow or failing discovery | Recreate the VM with 8 vCPU and 32 GB |
| SQL MI free offer not available | The instance becomes paid | Keep it stopped outside the demo |
