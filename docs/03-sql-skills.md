# Where the Microsoft SQL plugin skills are used

In short: three skills of the `microsoft-sql-migration` plugin are used in the demo. Two decide before the migration, one checks after it.

Plugin: <https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration>

| Skill | Step | Input | Output | What it is used for next |
|---|---|---|---|---|
| `recommend-migration-path` | 3 | `artifacts/03-input/recommend-profile.md`, built by `scripts/build-input.ps1` from what Catalyst discovered and assessed (step 1: the discovery and the latest completed Azure SQL assessment, required), what the Modernize CLI found in the code (step 2) and the customer's answers (`config/customer-answers.json`) | A target and a method with every option it weighed, or a shortlist when the input does not settle them | Once it names a target and a method: the Catalyst wave is set with them, and the prompt of the Modernize CLI plan is built from them (otherwise the CLI targets SQL Database by default). A shortlist stops the chain |
| `generate-migration-prerequisite-plan` | 3, then 5 | Step 3: the recommendation, once it names a target. Step 5: the evidence request of the Evidence phase, which adds the evidence of the scripts, of the last rehearsal and of step 4 | The list of what must be prepared, each item with the expected evidence. Then a verdict: "blocked", or "ready" once the evidence is provided | The verdict of step 5 is the go decision: the Freeze phase starts only with it |
| `validate-post-migration-data` | 6 | The old database and the new one | Same tables and same row counts: OK or not OK | It is the last approval of the wave |

## Where the chain stands

- **Modernize CLI alone** (step 2): its assessment recommends **Azure SQL Database** for the data, and App Service for the website ([artifacts/02-code-insights/index.md](../artifacts/02-code-insights/index.md)). It reads the website code, not the databases.
- **`recommend-migration-path`** ([card](../artifacts/03-recommendation.md), [JSON](../artifacts/03-recommendation.json)), run from the live CLI panel on 4 December, from the Catalyst discovery, the code analysis and the customer's answers: **shortlist, Azure SQL Managed Instance or Azure SQL Database**, confidence low. Catalyst had discovered SQL Server and both databases but had not assessed them, so nothing measured the dependencies (linked servers, SQL Agent, CLR, cross-database queries) that separate the two. The skill never names a target whose eligibility depends on an unmeasured blocker. What it asks first: the Azure SQL assessment of Catalyst, then a new recommendation.
- **What it settled anyway**: MI Link is unavailable (Express edition), transactional replication too (a 2014 publisher). SQL Server on Azure VM is eligible but goes against the managed PaaS the customer wants; Azure VMware Solution, Arc and containers are set aside by that preference.
- **Since then**: step 3 starts only once Catalyst has a completed Azure SQL assessment, and the prerequisite plan only once the recommendation names a target ([the chain](02-demo-flow.md#the-chain-each-step-reads-what-the-steps-before-produced)).

The prerequisite plans, the evidence register and the modernization plan in `artifacts/` were made in the morning rehearsal of 4 December, from a recommendation whose input was written by hand (SQL Managed Instance through Azure DMS offline). The cockpit lists them under "Out of date (earlier chain)" and no longer colours the "Ready to migrate?" tiles from them, until the chain produces new ones.

## Every option the skill weighed

The demo says what `recommend-migration-path` says, no less: the "Results" button of step 3 opens the current card, with every option it weighed, the rule behind each one, and the evidence that would settle what is still open. The wave and the Modernize CLI plan follow the target and method it selects; the `Restore` phase, which uses the Log Replay Service, stays a rehearsal tool ([step 5](02-demo-flow.md#step-5-in-detail)).
## Where they run

- **The first two**: in Copilot CLI, on the presenter's PC.
- **The third one**: on the server VM, through Bastion. SQL 2014 is private, and this skill requires Windows authentication on the source side.

## Also before Catalyst

`recommend-migration-path` can be used from the first customer meeting, with no measurement at all: it narrows the targets from the customer's answers and lists what Catalyst must measure to settle the rest, as the shortlist above shows.

## Bonus to try

Put the first two skills directly in the Modernize CLI, which accepts skills in the same format, and enforce their use with a rulebook.
