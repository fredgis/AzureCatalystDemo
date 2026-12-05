# Where the Microsoft SQL plugin skills are used

In short: three skills of the `microsoft-sql-migration` plugin are used in the demo. Two decide before the migration, one checks after it.

Plugin: <https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration>

| Skill | Step | Input | Output | What it is used for next |
|---|---|---|---|---|
| `recommend-migration-path` | 3 | `artifacts/03-input/recommend-profile.md`, built by `scripts/build-input.ps1` from what Catalyst discovered and assessed (step 1: the discovery and the latest completed Azure SQL assessment, required), what the Modernize CLI found in the code (step 2) and the customer's answers (`config/customer-answers.json`) | A target and a method with every option it weighed, or a shortlist when the input does not settle them | Once it names a target and a method: the Catalyst wave is set with them, and the prompt of the Modernize CLI plan is built from them (otherwise the CLI targets SQL Database by default). A shortlist stops the chain |
| `generate-migration-prerequisite-plan` | 3, then 5 | Step 3: the recommendation, once it names a target. Step 5: the evidence request of the Evidence phase, which adds the evidence of the scripts, of the last rehearsal and of step 4 | The list of what must be prepared, each item with the expected evidence. Then a verdict: "blocked", or "ready" once the evidence is provided | The verdict of step 5 is the go decision: the Freeze phase starts only with it |
| `validate-post-migration-data` | 6 | The old database and the new one | Same tables and same row counts: OK or not OK | It is the last approval of the wave |

## Where the chain stands

- **Modernize CLI alone** (Step 2): its assessment recommends Azure SQL Database for the data and App Service for the website ([artifacts/02-code-insights/index.md](../artifacts/02-code-insights/index.md)). It reads the website code, not the databases.
- **`recommend-migration-path`** ([card](../artifacts/03-recommendation.md), [JSON](../artifacts/03-recommendation.json)): run live on 4 December from the Catalyst discovery and Azure SQL assessment (`contoso-orders-sql-sql`), the Step 2 code report and the customer/DBA answers. Result: **Azure SQL Managed Instance** via **Azure DMS (offline)** (`controlPlane: azure-migrate`, status `provisional`), matching Catalyst. Azure SQL Database and SQL database in Fabric are ruled out by `CrossDatabaseReferences` and `ServiceBroker`; MI Link by SQL Server 2014 Express; LRS and DMS online by the SIMPLE recovery model.
- **`generate-migration-prerequisite-plan`** (Step 3 then Step 5): moved from `blocked` (1 missing `COM-009`, 18 unknown) to `unknown_requires_assessment` (0 missing, 9 confirmed, 4 not applicable, 8 open governance or 7-day baseline items) once `demo.ps1 -Phase Evidence` added the 19 verified sha256 records from Steps 1 to 4.
- **`validate-post-migration-data`** (Step 6): run from the Live CLI Step 6 preset over the private-network RowCount snapshot collected inside `CONTOSO-SQL14`, comparing all 5 user tables across `ContosoOrders` and `ContosoArchive`.

## Every option the skill weighed

The demo follows what `recommend-migration-path` selects: the Results view opens the current card with every target and method considered, the rule ID behind each verdict, and the evidence that closes what stays open. Both the Catalyst wave and the cockpit `Restore (DMS offline)` phase run Azure DMS offline with SQL MI's managed identity ([step 5](02-demo-flow.md#step-5-in-detail)).
## Where they run

All three skills run in Copilot CLI from the presenter's PC via the cockpit Live CLI panel. For `validate-post-migration-data` in Step 6, `scripts/phases/validation.ps1` (`DEMO_VALIDATE_COLLECT_ONLY=1`) first queries both private databases from inside `CONTOSO-SQL14` (Windows authentication on SQL Server 2014, Microsoft Entra token on SQL Managed Instance) and hands the snapshot to the skill.

## Also before Catalyst

`recommend-migration-path` can be used from the first customer meeting, with no measurement at all: it narrows the targets from the customer's answers and lists what Catalyst must measure to settle the rest, as the shortlist above shows.

## Bonus to try

Put the first two skills directly in the Modernize CLI, which accepts skills in the same format, and enforce their use with a rulebook.
