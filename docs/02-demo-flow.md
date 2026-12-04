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
| 5. Migrate and switch over | Catalyst | The wave: go decision, website freeze, backup, then DMS restores the databases on SQL MI. The Azure website takes over, and its page shows "Azure SQL Managed Instance". | 10 min |
| 6. Check | `validate-post-migration-data` skill | Both databases have the same tables and the same row counts. Last approval of the wave. | 3 min |

## Before the demo

- **2 days before**: deployment, appliance registration, discovery start. Catalyst needs time to collect SQL data and performance history.
- **The day before**: Catalyst assessments, one full rehearsal, then a Reset.
- **On the day**: the cockpit must show "Ready for the demo".

## Short version (15 min)

- **Live**: steps 1, 3 and 5.
- **The rest**: shown from the rehearsal results.
