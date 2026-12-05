# The demo flow

In short: 6 steps (live cutover in **12 min 45 s** from freeze to validated, with **8 min 47 s** of downtime; full narrated presentation in about 15 to 25 minutes using replays for long commands). The SQL skills step in at steps 3, 5 (Go) and 6.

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

Modernize CLI runs against the customer code as deployed on `CONTOSO-SQL14`: tag `legacy-2014` of `contoso-orders`, checked out in an isolated git worktree (`legacy-2014\contoso-orders`, next to the clone) through `scripts/modernize.ps1` ([ADR 0005](adr/0005-modernize-on-pc.md)), which copies outputs into `artifacts/`. `main` stays on `legacy-2014`, while the modernized branch (`modernize/to-azure`) remains open as [PR #3](https://github.com/fredgis/contoso-orders/pull/3) for live review.

| Action | Command | Result |
|---|---|---|
| Assess | `./scripts/modernize.ps1 assess --source . --format markdown --model claude-haiku-5.5 --no-tty` | Report in `artifacts/02-code-insights/` |
| Plan | `./scripts/build-input.ps1 -For plan`, then `./scripts/modernize.ps1 plan create (Get-Content -Raw artifacts/04-input/plan-prompt.txt) --plan-name to-azure --language dotnet --assess-file-path (Resolve-Path artifacts/02-code-insights/aggregate-report.json).Path --overwrite --model claude-haiku-5.5 --no-tty` | Plan in `artifacts/04-modernization-plan/`: SQL MI with managed identity, CVE check, deployment |
| Execute | `./scripts/build-input.ps1 -For execute`, then `./scripts/modernize.ps1 plan execute (Get-Content -Raw artifacts/04-input/execute-prompt.txt) --plan-name to-azure --model claude-haiku-5.5 --no-tty` (starts a branch `modernize/to-azure-<date>` from `legacy-2014` in the worktree) | Commits on the new branch and an open pull request |
| Deploy | `./scripts/demo.ps1 -Phase Deploy` | Website on App Service behind the "coming soon" page until cutover |

The plan reads the Step 2 report (`--assess-file-path`) and a prompt built from Step 3's recommendation. Without Step 3, Modernize CLI targets Azure SQL Database by default. When Step 3 recommends a target the demo does not have provisioned, the prompt is not built.

In [PR #3](https://github.com/fredgis/contoso-orders/pull/3), Modernize CLI replaced `System.Data.SqlClient` with `Microsoft.Data.SqlClient 6.0.2` and `Azure.Identity`, removed the SQL password from `Web.config`, and upgraded `System.Security.Cryptography.Pkcs` from `8.0.1` to `8.0.2` to clear two CVEs. The branch also carries a one-line `AntiForgeryConfig` fix in `Global.cs` for App Service Entra Easy Auth.

## Step 5 in detail

The Catalyst wave drives the cutover, and each step has a matching script so it can run or replay on its own.

| Wave step | Type | What runs | Evidence in `artifacts/` |
|---|---|---|---|
| Go decision | Approval | Step 3 recommends Azure DMS offline, and `generate-migration-prerequisite-plan` runs again with the evidence register. Starting the migration is a human Go decision by the presenter, recorded in `05-freeze.json` | `03-prerequisite-plan-with-evidence.json`, `05-freeze.json` |
| Freeze | Manual | `demo.ps1 -Phase Freeze`: maintenance page, no session left on the databases | `05-freeze.json` |
| Backup | Manual | `demo.ps1 -Phase Backup`: backups WITH CHECKSUM, verified, sent to the private storage | `05-backup.json` |
| Migrate the databases | Catalyst / Azure DMS (offline) | `demo.ps1 -Phase Restore` (cockpit **Restore (DMS offline)** button) runs Azure DMS offline through `ContosoDMSDemo` (`Microsoft.DataMigration/databaseMigrations`, `authType: ManagedIdentity`), so SQL Managed Instance restores directly from the private keyless storage account | `05-restore.json`, with the DMS service and method |
| Switch over | Manual | `demo.ps1 -Phase Cutover`: website identity on SQL MI, connection string, website online | `05-cutover.json` |
| Validate | Live CLI (SQL skill) | `validate-post-migration-data` via the Live CLI Step 6 preset (`before` runs `demo.ps1 -Phase Validation` inside `CONTOSO-SQL14` to collect the private-network RowCount snapshot) | `06-validation.md` |
| Close | Approval | Validation accepted | - |

A completed Catalyst wave run locks for good. In a rehearsal, stop before final sign-off, cancel the run in Catalyst (wave -> Execution runs -> Cancel), and run `demo.ps1 -Phase Reset` so the next run starts clean. Sign off the wave only during the real demo.

## Step 6 in detail

Step 6 runs directly from the cockpit Live CLI panel using the `validate` preset. Its `before` hook runs `demo.ps1 -Phase Validation` with `DEMO_VALIDATE_COLLECT_ONLY=1` inside `CONTOSO-SQL14` (Windows authentication on SQL Server 2014 and a Microsoft Entra token on SQL Managed Instance) to save the private-network RowCount snapshot to `artifacts/06-validation-script.json`. Copilot CLI then runs `validate-post-migration-data` against that snapshot and the Step 5 cutover artifacts, writing `artifacts/06-validation.md`.

## Before the demo

Two days before the session, deploy the environment, register the appliance, and start discovery so Catalyst has time to collect SQL metadata and performance history. The day before, create the Catalyst assessments, run one full rehearsal, and run `Reset`. On the day of the demo, verify that the cockpit **Rehearsal tools** drawer reads "Ready for the demo".

## Short version (15 min)

Run Steps 1, 3, and 5 live, and show Steps 2, 4, and 6 from the recorded results and replays.
