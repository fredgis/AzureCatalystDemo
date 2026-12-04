# Where the Microsoft SQL plugin skills are used

In short: three skills of the `microsoft-sql-migration` plugin are used in the demo. Two decide before the migration, one checks after it.

Plugin: <https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration>

| Skill | Step | Input | Output | What it is used for next |
|---|---|---|---|---|
| `recommend-migration-path` | 3 | `artifacts/03-input/recommend-profile.md`, built by `scripts/build-input.ps1` from what Catalyst discovered (step 1), what the Modernize CLI found in the code (step 2) and the customer's answers (`config/customer-answers.json`) | "SQL Managed Instance, offline migration with DMS", and why not the other options | The Catalyst wave is set with this target and method; the prompt of the Modernize CLI plan is built from it (otherwise the CLI targets SQL Database by default) |
| `generate-migration-prerequisite-plan` | 3 | The recommendation, then the evidence request of the Evidence phase | The list of what must be prepared, each item with the expected evidence. Then a verdict: "blocked", or "ready" once the evidence is provided | The "ready" verdict is the go decision: the Freeze phase starts only with it |
| `validate-post-migration-data` | 6 | The old database and the new one | Same tables and same row counts: OK or not OK | It is the last approval of the wave |

## Seen in rehearsal

These results come from the rehearsal of 4 December, whose skill input was still written by hand. The next run of step 3 builds it from the outputs of steps 1 and 2 ([the chain](02-demo-flow.md#the-chain-each-step-reads-what-the-steps-before-produced)).

- **Modernize CLI alone**: its assessment recommends **Azure SQL Database** for the data, and App Service for the website ([artifacts/02-code-insights/index.md](../artifacts/02-code-insights/index.md)). It does not see that the customer history view joins the two databases.
- **`recommend-migration-path`** ([card](../artifacts/03-recommendation.md), [JSON](../artifacts/03-recommendation.json)): **SQL Managed Instance General Purpose, via Azure DMS offline in a Catalyst wave**. SQL Database is ruled out by the cross-database view, MI Link by SQL Server 2014 Express. Status `provisional`, confidence `low` until the Blob path and the move off the SQL login are proven.
- **`generate-migration-prerequisite-plan`** ([plan](../artifacts/03-prerequisite-plan.md), [JSON](../artifacts/03-prerequisite-plan.json)): verdict **`blocked`**. Three items are known unmet: the instance is still being created, its identity lacks Directory Readers, and the application still uses a SQL login. Twelve more items wait for evidence: Catalyst assessment, connectivity tests, unencrypted backups, sign-offs, rollback.
- **The decision then drives the other tools**: the SQL MI target goes into the Modernize CLI plan prompt, and the prerequisite verdict becomes the go decision of the Catalyst wave.
- **`generate-migration-prerequisite-plan` again, with the evidence** ([plan](../artifacts/03-prerequisite-plan-with-evidence.md), [JSON](../artifacts/03-prerequisite-plan-with-evidence.json)): run from the live CLI panel, which first rebuilt [prerequisite-request.json](../artifacts/03-evidence/prerequisite-request.json) with the `Evidence` phase, from the recommendation, the evidence of the scripts and of the last rehearsal, and the customer's answers. The skill checked the sha256 of all 16 evidence files, and only accepted what a record fully proves. Verdict **`unknown_requires_assessment`**: nothing is missing any more (it was 3), 7 items are confirmed, 4 do not apply, and 10 are not established yet. What is still open, as the skill wrote it:

  | Still open | What closes it | Owner given by the skill |
  |---|---|---|
  | COM-002, P23-002 | The Azure SQL assessment of Azure Catalyst with no blocking finding, and an inventory of the instance objects (logins, configuration, Agent jobs, linked servers) | Database architect |
  | COM-003 | An approved sizing for General Purpose 4 vCores against the baseline, and quota and capacity evidence | Azure platform owner |
  | COM-004, P23-003 | The target permissions, and a role assignment export that covers the migration identity | Security owner |
  | COM-007 | A Query Store or DMV baseline, and a measured transfer test of the backup and restore path | Performance owner |
  | COM-008 | Signed acceptance criteria: RPO and RTO in business units, the freeze window, the go/no-go authority | Business and service owners |
  | COM-009 | The authentication model, the inventory of connection strings and jobs, and the approved switch plan | Application owner |
  | P23-004 | The RESTORE HEADERONLY output for the backup of the second database | Storage owner |
  | P23-008 | The signed change request, and a dry run through the DMS offline path (the rehearsal used the Log Replay Service) | Business owner |

  The cockpit colours the tiles of "Ready to migrate?" from this plan, not from the scripts. What the scripts can reach is proven; what is left is measured by Catalyst or signed by a person.

To generate the plan again from the same evidence, run `demo.ps1 -Phase Evidence`, then give `artifacts/03-evidence/prerequisite-request.json` to the skill in Copilot CLI and save its output as `artifacts/03-prerequisite-plan-with-evidence.md` and `.json`. The cockpit then shows the new verdict and colours the tiles from it.

## Why not the other options

- **SQL Database is ruled out**: a view in `ContosoOrders` reads `ContosoArchive`, and these cross-database queries do not work on SQL Database.
- **MI Link is not possible**: it needs SQL Server 2016 or later, and the source is 2014.
- **An offline migration is enough**: the customer accepts a planned downtime. It is also the method that Catalyst waves run.

## Where they run

- **The first two**: in Copilot CLI, on the presenter's PC.
- **The third one**: on the server VM, through Bastion. SQL 2014 is private, and this skill requires Windows authentication on the source side.

## Also before Catalyst

`recommend-migration-path` can be used from the first customer meeting. With no measurement at all, it already says: "probably SQL MI, to be confirmed with Catalyst".

## Bonus to try

Put the first two skills directly in the Modernize CLI, which accepts skills in the same format, and enforce their use with a rulebook.
