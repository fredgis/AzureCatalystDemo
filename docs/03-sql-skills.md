# Where the Microsoft SQL plugin skills are used

In short: three skills of the `microsoft-sql-migration` plugin are used in the demo. Two decide before the migration, one checks after it.

Plugin: <https://github.com/microsoft/microsoft-sql/tree/main/plugins/microsoft-sql-migration>

| Skill | Step | Input | Output | What it is used for next |
|---|---|---|---|---|
| `recommend-migration-path` | 3 | What Catalyst measured, plus a few business answers: downtime allowed on Sunday, PaaS wanted… | "SQL Managed Instance, offline migration with DMS", and why not the other options | The Catalyst wave is set with this target and method, and the Modernize CLI is told to target SQL MI (otherwise it targets SQL Database by default) |
| `generate-migration-prerequisite-plan` | 3 | The recommendation | The list of what must be prepared, each item with the expected evidence. Then a verdict: "blocked", or "ready" once the evidence is provided | The "ready" verdict is the go decision for the migration in the Catalyst wave |
| `validate-post-migration-data` | 6 | The old database and the new one | Same tables and same row counts: OK or not OK | It is the last approval of the wave |

## Seen in rehearsal

On its own, the Modernize CLI assessment recommends **Azure SQL Database** for the data, and App Service for the website ([artifacts/02-code-insights/index.md](../artifacts/02-code-insights/index.md)). It does not see that the customer history view joins the two databases. `recommend-migration-path` brings the SQL Managed Instance decision, which is then given to the Modernize CLI plan.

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
