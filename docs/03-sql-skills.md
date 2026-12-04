# Where the Microsoft SQL plugin skills are used

In short: three skills of the `microsoft-sql-migration` plugin are used in the demo. Two decide before the migration, one checks after it.

Plugin: <https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration>

| Skill | Step | Input | Output | What it is used for next |
|---|---|---|---|---|
| `recommend-migration-path` | 3 | `artifacts/03-input/recommend-profile.md`, built by `scripts/build-input.ps1` from what Catalyst discovered and assessed (step 1; the Azure SQL assessment once it has run), what the Modernize CLI found in the code (step 2) and the customer's answers (`config/customer-answers.json`) | "SQL Managed Instance, offline migration with DMS", and why not the other options | The Catalyst wave is set with this target and method; the prompt of the Modernize CLI plan is built from it (otherwise the CLI targets SQL Database by default) |
| `generate-migration-prerequisite-plan` | 3, then 5 | Step 3: the recommendation. Step 5: the evidence request of the Evidence phase, which adds the evidence of the scripts, of the last rehearsal and of step 4 | The list of what must be prepared, each item with the expected evidence. Then a verdict: "blocked", or "ready" once the evidence is provided | The verdict of step 5 is the go decision: the Freeze phase starts only with it |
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

## Every option the skill weighed

The demo says what `recommend-migration-path` says, no less. Its result (the "Results" button of step 3) holds every option it weighed; in the rehearsal recommendation ([JSON](../artifacts/03-recommendation.json)):

| | What the skill says | Why |
|---|---|---|
| **Selected** | SQL Managed Instance, General Purpose, Azure DMS offline, run by the Catalyst wave. Status provisional, confidence low | The only managed target that keeps the cross-database view; the customer accepts an offline window and migrates with Catalyst waves |
| **Alternative target** | SQL Server on Azure VM, same method | Wins if the website cannot leave its SQL login before the window (SQL MI is Entra-only here), or if fully managed PaaS is no longer required |
| **Also possible, to confirm** | Native backup and restore; BACPAC (secondary) | Native restore is the simplest route and the strongest fallback on the same target; it would win without the Catalyst wave as orchestrator |
| **Methods ruled out** | DMS online, Log Replay Service, MI Link, transactional replication | DMS online and LRS need the FULL recovery model, and both databases run in SIMPLE; MI Link needs SQL Server 2016 and not Express; replication needs a 2016 publisher |
| **Targets ruled out** | Azure SQL Database, SQL database in Fabric | The cross-database view is not supported there |
| **Set aside by preference** | Azure VMware Solution, SQL MI enabled by Azure Arc, containers, staying on site with Arc | The customer wants managed PaaS and states no VMware, Kubernetes or edge need |

The demo follows the selected option: the wave runs Azure DMS offline. The `Restore` phase, which uses the Log Replay Service, is a rehearsal tool only, since the skill rules LRS out ([step 5](02-demo-flow.md#step-5-in-detail)).

## Where they run

- **The first two**: in Copilot CLI, on the presenter's PC.
- **The third one**: on the server VM, through Bastion. SQL 2014 is private, and this skill requires Windows authentication on the source side.

## Also before Catalyst

`recommend-migration-path` can be used from the first customer meeting. With no measurement at all, it already says: "probably SQL MI, to be confirmed with Catalyst".

## Bonus to try

Put the first two skills directly in the Modernize CLI, which accepts skills in the same format, and enforce their use with a rulebook.
