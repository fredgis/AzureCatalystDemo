# The demo flow

In short: 6 steps, about 35 minutes. The SQL skills step in at steps 3 and 6.

Three windows on screen: the cockpit (the common thread), the Azure portal (Catalyst) and the terminal (Copilot CLI and Modernize CLI).

| Step | Tool | What the audience sees | Time |
|---|---|---|---|
| 0. Starting point | - | The Contoso Orders website runs on the old server, and its page shows "SQL Server 2014". | 1 min |
| 1. Discover | Catalyst | What the appliance found: the server, the SQL instance, the 2 databases, the website, the performance data. Then the Azure SQL assessment (Assess > Azure SQL in the portal): the readiness of each Azure SQL target for the instance and each database, and the issues it finds, such as the view of `ContosoOrders` that reads `ContosoArchive` by a three-part name. | 6 min |
| 2. Read the code | Modernize CLI | The Modernize CLI analyses the code of the website as it runs on the old server (tag `legacy-2014`): what must change to run on Azure. Its report feeds steps 3 and 4. Not wired yet: starting it from Catalyst (Add code insights > GitHub Copilot modernization, with the configuration file of Catalyst) so that the report also shows up in Catalyst. | 4 min |
| 3. Decide | SQL skills | `recommend-migration-path` picks the target and the method, and says which other options it weighed: an alternative target, the methods and targets it rules out. `generate-migration-prerequisite-plan` lists what must be prepared and gives a first verdict. | 7 min |
| 4. Adapt the code | Modernize CLI | Plan, then execution: the website moves to a managed identity to reach the target of step 3, with no password. It is then deployed to App Service. | 5 min |
| 5. Migrate | SQL skills, then Catalyst | The go: the prerequisite plan again, with the evidence, including the code of step 4. Then the wave: website freeze, backup, the method of step 3 moves the databases to its target (the demo has SQL Managed Instance in place, and the wave runs Azure DMS). The Azure website takes over, and its page shows the engine it reads. | 10 min |
| 6. Check | `validate-post-migration-data` skill | Both databases have the same tables and the same row counts. Last approval of the wave. | 3 min |

## The chain: each step reads what the steps before produced

Nothing is typed between two steps. The only hand-written input is what the customer answered, in `config/customer-answers.json`: business answers, never a technical fact. `scripts/build-input.ps1` builds the input of a step from the outputs before it, and the live CLI panel runs it first; when an output is missing, the step does not run and says which step comes first.

| Step | Reads | Produces |
|---|---|---|
| 1. Discover | The customer's server, through the appliance | In Catalyst: the server, SQL Server, its databases and websites, then the Azure SQL assessment, which step 3 requires |
| 2. Read the code | The `contoso-orders` repository | `artifacts/02-code-insights/`, the report of the Modernize CLI |
| 3. Recommendation | `artifacts/03-input/recommend-profile.md`, built from step 1 (read from Catalyst: the discovery and the latest completed Azure SQL assessment; without that assessment, step 3 does not start), step 2 and the customer's answers | `artifacts/03-recommendation.json`: a target and a method, or a shortlist when the input does not settle them |
| 3. Prerequisite plan | The recommendation, once it names a target (a shortlist stops the chain here) | `artifacts/03-prerequisite-plan.json` |
| 4. Modernization plan | `artifacts/04-input/plan-prompt.txt`, built from the recommendation, the code analysis, the target as deployed and the customer's scope | `artifacts/04-modernization-plan/`: plan and tasks |
| 4. Execution | `artifacts/04-input/execute-prompt.txt`, built from the tasks of the plan | Commits and a pull request; the Deploy phase publishes it (`04-deploy.json`) |
| 5. Go decision | `artifacts/03-evidence/prerequisite-request.json`, built by the Evidence phase from the recommendation, the evidence of the Prepare phase and of the last rehearsal, the code adapted in step 4 (the switch of the website to its managed identity) and the customer's answers | `artifacts/03-prerequisite-plan-with-evidence.json`, whose verdict is the go |
| 5. Migrate | The go (method of step 3 and verdict of the plan with the evidence), and the databases listed by step 1 | `05-freeze.json` (with the go), `05-backup.json`, `05-restore.json`, `05-cutover.json` |
| 6. Check | The databases of step 5 | `06-validation.md` |

## Step 4 in detail

The Modernize CLI works on the code of the customer as it runs on CONTOSO-SQL14: the `legacy-2014` tag of `contoso-orders`, in its own git worktree (`legacy-2014\contoso-orders`, next to the clone), through `scripts/modernize.ps1` ([ADR 0005](adr/0005-modernize-on-pc.md)), which also copies its outputs to `artifacts/`. The clone, on `main` with the modernization of the rehearsal merged, is never analysed: step 2 would otherwise read code that is already migrated.

| Action | Command | Result |
|---|---|---|
| Assess | `./scripts/modernize.ps1 assess --source . --format markdown --model claude-haiku-5.5 --no-tty` | Report in `artifacts/02-code-insights/` |
| Plan | `./scripts/build-input.ps1 -For plan`, then `./scripts/modernize.ps1 plan create (Get-Content -Raw artifacts/04-input/plan-prompt.txt) --plan-name to-azure --language dotnet --assess-file-path (Resolve-Path artifacts/02-code-insights/aggregate-report.json).Path --overwrite --model claude-haiku-5.5 --no-tty` | Plan in `artifacts/04-modernization-plan/`: SQL MI with managed identity, CVE check, deployment |
| Execute | `./scripts/build-input.ps1 -For execute`, then `./scripts/modernize.ps1 plan execute (Get-Content -Raw artifacts/04-input/execute-prompt.txt) --plan-name to-azure --model claude-haiku-5.5 --no-tty`: the script first creates the branch `modernize/to-azure-<date>` from `legacy-2014` in the worktree | Commits on the branch, then a pull request, merged |
| Deploy | `./scripts/demo.ps1 -Phase Deploy` | Website on App Service, behind the "coming soon" page until the cutover |

The plan reads the report of step 2 (`--assess-file-path`) and a prompt built from the recommendation of step 3: without it, the Modernize CLI targets Azure SQL Database. When step 3 recommends a target the demo does not have, the prompt is not built.

Rehearsal result: [pull request #1](https://github.com/fredgis/contoso-orders/pull/1), merged. The Modernize CLI changed 3 files: the SQL client, the package references and `Web.config`, which now holds no password. It also fixed 2 CVEs. The original code stays available under the `legacy-2014` tag; each live execution starts a new branch from it.

## Step 5 in detail

The Catalyst wave drives the cutover. Each wave step has its script, so a step can be replayed on its own.

| Wave step | Type | What runs | Evidence in `artifacts/` |
|---|---|---|---|
| Go decision | Approval | Step 3 recommends Azure DMS offline, and `generate-migration-prerequisite-plan` runs again with the evidence register. Starting the migration is a human Go decision by the presenter, with the skill verdict recorded in `05-freeze.json` | `03-prerequisite-plan-with-evidence.json`, `05-freeze.json` |
| Freeze | Manual | `demo.ps1 -Phase Freeze`: maintenance page, no session left on the databases | `05-freeze.json` |
| Backup | Manual | `demo.ps1 -Phase Backup`: backups WITH CHECKSUM, verified, sent to the private storage | `05-backup.json` |
| Migrate the databases | Catalyst / Azure DMS (offline) | The method step 3 selects: `demo.ps1 -Phase Restore` (and the cockpit **Restore (DMS offline)** button) runs Azure DMS offline through `ContosoDMSDemo` (`Microsoft.DataMigration/databaseMigrations`, `authType: ManagedIdentity`), so SQL Managed Instance restores directly from the private keyless storage account with no SAS, no storage key, and no SHIR | `05-restore.json`, with the DMS service and method |
| Switch over | Manual | `demo.ps1 -Phase Cutover`: website identity on SQL MI, connection string, website online | `05-cutover.json` |
| Validate | Live CLI (SQL skill) | `validate-post-migration-data` skill via the Live CLI Step 6 preset (`before` runs `demo.ps1 -Phase Validation` inside `CONTOSO-SQL14` to collect the private-network RowCount snapshot) | `06-validation.md` |
| Close | Approval | The validation is OK | - |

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
