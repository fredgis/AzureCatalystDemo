# The demo flow

In short: 6 steps, about 35 minutes. The SQL skills step in at steps 3 and 6.

Three windows on screen: the cockpit (the common thread), the Azure portal (Catalyst) and the terminal (Copilot CLI and Modernize CLI).

| Step | Tool | What the audience sees | Time |
|---|---|---|---|
| 0. Starting point | — | The Contoso Orders website runs on the old server, and its page shows "SQL Server 2014". | 1 min |
| 1. Discover | Catalyst | What the appliance found: the server, the SQL instance, the 2 databases, the website, the performance data. The SQL assessment says: SQL Managed Instance ready, SQL Database not ready. | 6 min |
| 2. Read the code | Catalyst + Modernize CLI | From Catalyst, we start the code analysis of the website. The required changes show up in Catalyst. | 4 min |
| 3. Decide | SQL skills | `recommend-migration-path` picks the target and the method. `generate-migration-prerequisite-plan` lists what must be prepared and gives a verdict. | 7 min |
| 4. Adapt the code | Modernize CLI | Plan, then execution: the website moves to a managed identity to reach SQL MI, with no password. It is then deployed to App Service. | 5 min |
| 5. Migrate | Catalyst | The wave: go decision, website freeze, backup, then DMS restores the databases on SQL MI. The Azure website takes over, and its page shows "Azure SQL Managed Instance". | 10 min |
| 6. Check | `validate-post-migration-data` skill | Both databases have the same tables and the same row counts. Last approval of the wave. | 3 min |

## Step 4 in detail

The Modernize CLI works on the `contoso-orders` repository, through `scripts/modernize.ps1` ([ADR 0005](adr/0005-modernize-on-pc.md)). The prompts are versioned in `config/`.

| Action | Command | Result |
|---|---|---|
| Assess | `./scripts/modernize.ps1 assess --source . --format markdown --no-tty` | Report in `artifacts/02-code-insights/` |
| Plan | `./scripts/modernize.ps1 plan create (Get-Content -Raw config/modernize-plan-prompt.txt) --plan-name to-azure --language dotnet --no-tty` | Plan in `artifacts/04-modernization-plan/`: SQL MI with managed identity, CVE check, deployment |
| Execute | In `contoso-orders`, `git checkout -b modernize/to-azure legacy-2014`, then `./scripts/modernize.ps1 plan execute (Get-Content -Raw config/modernize-execute-prompt.txt) --plan-name to-azure --no-tty` | Commits on the branch, then a pull request, merged |
| Deploy | `./scripts/demo.ps1 -Phase Deploy` | Website on App Service, behind the "coming soon" page until the cutover |

The plan prompt carries the decision of the SQL skills: without it, the Modernize CLI targets Azure SQL Database.

Rehearsal result: [pull request #1](https://github.com/fredgis/contoso-orders/pull/1), merged. The Modernize CLI changed 3 files: the SQL client, the package references and `Web.config`, which now holds no password. It also fixed 2 CVEs. The original code stays available under the `legacy-2014` tag. To replay the step live, start a new branch from that tag.

## Step 5 in detail

The Catalyst wave drives the cutover. Each wave step has its script, so a step can be replayed on its own.

| Wave step | Type | What runs | Evidence in `artifacts/` |
|---|---|---|---|
| Go decision | Approval | The `generate-migration-prerequisite-plan` verdict is "ready" | `03-prerequisite-plan.md` |
| Freeze | Manual | `demo.ps1 -Phase Freeze`: maintenance page, no session left on the databases | `05-freeze.json` |
| Backup | Manual | `demo.ps1 -Phase Backup`: backups WITH CHECKSUM, verified, sent to the private storage | `05-backup.json` |
| Migrate the databases | Catalyst (DMS, offline) | Restore on SQL MI. Fallback: `demo.ps1 -Phase Restore` (same engine, Log Replay Service) | `05-restore.json` |
| Switch over | Manual | `demo.ps1 -Phase Cutover`: website identity on SQL MI, connection string, website online | `05-cutover.json` |
| Validate | Manual | `validate-post-migration-data` skill, on the customer server | `06-validation.md` |
| Close | Approval | The validation is OK | — |

**Replaying the wave**: a wave whose run completes is locked for good, with no new run and no change. In a rehearsal, stop before the final sign-off: cancel the run in Catalyst (wave, Execution runs, Cancel), then run `demo.ps1 -Phase Reset`. The next run starts from the first step. Sign off the wave only in the real demo.

## Step 6 in detail

On `CONTOSO-SQL14`, through Bastion, start `copilot` in PowerShell and ask:

> Validate the migration with the validate-post-migration-data skill. Source: this server, SQL Server 2014, Windows authentication. Target: Azure SQL Managed Instance `<instance FQDN>`, Microsoft Entra authentication through the Azure CLI sign-in. Databases: ContosoOrders and ContosoArchive, same names on both sides. Quiesced comparison: the source is frozen since the Freeze step. RowCount profile. Save the report to `C:\ContosoOps\06-validation.md`.

Then `demo.ps1 -Phase Validation` copies the report into `artifacts/06-validation.md`. In a rehearsal without the skill, the same phase compares the tables and row counts itself (same `RowCount` profile) and labels the result as a rehearsal check.

## Before the demo

- **2 days before**: deployment, appliance registration, discovery start. Catalyst needs time to collect SQL data and performance history.
- **The day before**: Catalyst assessments, one full rehearsal, then a Reset.
- **On the day**: the "Rehearsal tools" drawer of the cockpit must say "Ready for the demo".

## Short version (15 min)

- **Live**: steps 1, 3 and 5.
- **The rest**: shown from the rehearsal results.
