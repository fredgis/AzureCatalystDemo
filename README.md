<p align="center">
  <img src="docs/media/banner.jpg" alt="Contoso SQL 2014 to Azure: an old server and its website move to Azure, live, in 35 minutes" width="100%">
</p>

<p align="center">
  <a href="#the-demo-in-6-steps"><b>The 6 steps</b></a> &nbsp;·&nbsp;
  <a href="#before-and-after"><b>Before and after</b></a> &nbsp;·&nbsp;
  <a href="#how-the-session-runs"><b>How the session runs</b></a> &nbsp;·&nbsp;
  <a href="#run-it"><b>Run it</b></a> &nbsp;·&nbsp;
  <a href="#play-it-again"><b>Play it again</b></a> &nbsp;·&nbsp;
  <a href="docs/README.md"><b>All the docs</b></a>
</p>

An old SQL Server 2014 server and its website move to Azure, live, in front of an audience. Three Microsoft tools share the work, and each one does a part the others do not:

- **Azure Catalyst** (the new Azure Migrate) finds the server, measures it, and moves the databases.
- **The Modernize CLI** (GitHub Copilot modernization) updates the website code and deploys it.
- **The SQL skills** (Microsoft SQL plugin for Copilot CLI) decide what to do, list what must be ready, and check the result.

## The demo in 6 steps

![The demo in 6 steps: discover, read the code, decide, adapt the code, migrate, check](docs/media/architecture-flow.svg)

| Step | What happens | What the audience sees |
|---|---|---|
| **1. Discover**<br>Azure Catalyst | The Catalyst appliance looks at the customer's server and sends its inventory and performance to Azure; Catalyst then assesses SQL Server for Azure SQL. | The server, SQL Server 2014, its 2 databases and the website in the Catalyst portal, then what each Azure SQL target would need. |
| **2. Read the code**<br>Modernize CLI | The Modernize CLI reads the website code, as it runs on the old server (tag `legacy-2014`). Its report feeds steps 3 and 4; it is not sent to Catalyst yet. | What must change in the code to run on Azure. |
| **3. Decide**<br>SQL skills | `recommend-migration-path` picks the target and the method from what Catalyst measured, the code analysis and the customer's answers. `generate-migration-prerequisite-plan` lists what must be ready, with the evidence for each item. | The decision with every option the skill weighed: the target and method it selects, its alternative, the methods and targets it rules out and why. The first checklist and its verdict. |
| **4. Adapt the code**<br>Modernize CLI | The Modernize CLI changes the website to sign in with its own Azure identity, opens a pull request, and deploys it to App Service. | A pull request with no password left in the code. The new website waits behind a "coming soon" page. |
| **5. Migrate**<br>Azure Catalyst | The go first: `generate-migration-prerequisite-plan` again, with the evidence, including the code adapted in step 4. Then the Catalyst wave runs the method the skill selected: approval, the old website pauses, final backups, the databases move to the target of step 3 (the demo has SQL Managed Instance in place), switch-over. | The verdict turns into the go. The old website shows "maintenance", then the new one opens and shows the engine it reads. |
| **6. Check**<br>SQL skills | `validate-post-migration-data` compares the two sides. | Same tables, same row counts. |

Each step reads only what the steps before it produced, and nothing is typed in between: the only hand-written input is what the customer answered ([the chain](docs/02-demo-flow.md#the-chain-each-step-reads-what-the-steps-before-produced)).

## Before and after

### Before: one server at Contoso

![Before: one server with IIS and SQL Server 2014](docs/media/architecture-before.svg)

1. SQL Server 2014 is out of support since July 2024: no more security updates.
2. The website password sits in a file on the server.
3. One server does everything: no high availability, backups by hand.

### After: Contoso on Azure

![After: App Service and SQL Managed Instance on a private network](docs/media/architecture-after.svg)

1. SQL Managed Instance: a supported engine, patched and backed up by Azure.
2. No password anywhere: the website signs in with its managed identity.
3. Private network: the database has no public endpoint.
4. Every user signs in with Microsoft Entra ID.

## How the session runs

| When | What | Time |
|---|---|---|
| **Two days before** | Build everything with `demo.ps1`, register the Catalyst appliance, start the discovery. Catalyst needs time to collect the performance history. | 1 hour, mostly waiting |
| **The day before** | Run the Catalyst assessment, rehearse the whole demo once, then `Reset`. | 30 minutes |
| **On stage** | Open the cockpit, then play the 6 steps. | 35 minutes |
| **After** | `Reset` to play it again, or `Teardown` to delete everything. | 2 minutes |

On stage, a local page, the cockpit, shows where you are, what to open next, and the architecture live:

```powershell
node cockpit/server.js        # then open http://localhost:8080
```

### The cockpit

![The cockpit: the 6 steps and the architecture live](docs/media/cockpit.png)

From top to bottom: how fresh the state is (it updates by itself), the 6 steps with their result, the architecture with the live state of every part, the links to open, the prerequisites and the migration run, then the rehearsal tools, which also say whether the demo is ready. Details in [04-cockpit.md](docs/04-cockpit.md), buttons [at the end](#cockpit-buttons).

### How it moves

The numbers are the 6 steps. Both sides are private, like at a real customer: the customer's datacenter is a private network in Azure, linked to the target by a network peering, its VPN.

![During the migration: the appliance, Catalyst, the backups and the code, step by step](docs/media/architecture-during.svg)

## What gets built

| Where | What |
|---|---|
| **The customer's datacenter**, a private network in Azure | One small server with SQL Server 2014 and the website, and the Catalyst appliance. No public address: reached through Azure Bastion. |
| **The target in Azure** | SQL Managed Instance (free offer), App Service with Microsoft Entra sign-in, private storage for the backups, the Catalyst project. |
| **GitHub** | `contoso-orders`, the website code, like a customer's repository. The Modernize CLI opens its pull request there. |
| **The presenter's PC** | Copilot CLI with the SQL skills, the Modernize CLI, and the cockpit. |

Everything is automatic except two gestures: one device-code sign-in when the appliance registers with Catalyst (Microsoft requires a user for that), and the approval of the wave steps on stage.

## Run it

```powershell
Copy-Item .env.example .env          # then fill in the subscription and the tenant
./scripts/demo.ps1 -Phase Bootstrap   # resource group and providers
./scripts/demo.ps1 -Phase Infra       # network, VMs, SQL Managed Instance, App Service
./scripts/demo.ps1 -Phase Source      # SQL Server 2014 and its databases
./scripts/demo.ps1 -Phase App         # the old website, and its code on GitHub
./scripts/demo.ps1 -Phase Catalyst    # the Catalyst project, its sites and the appliance key
./scripts/demo.ps1 -Phase Appliance   # the appliance: installed, registered (one sign-in), discovering
./scripts/demo.ps1 -Phase Status -Deep
```

Every phase can run again safely: it checks first, and only acts when something is missing. The full list, with the migration phases and what to do when something fails, is in [05-operations.md](docs/05-operations.md).

## Play it again

After a rehearsal or a session, one command puts the demo back at its starting point, in about 2 minutes, without redeploying anything:

```powershell
./scripts/demo.ps1 -Phase Reset       # or the Reset button in the cockpit, "Rehearsal tools"
```

| Reset puts back | Reset keeps |
|---|---|
| SQL Server 2014 online with the old website, and its background activity | The Azure resources, the appliance and everything Catalyst discovered and measured |
| SQL Managed Instance empty: the migrated databases are deleted | The modernized website on App Service, its identity and its database login |
| The "coming soon" page on the new website | The analysis results: code insights, recommendation, prerequisite plans |
| | The evidence of the run, filed under `artifacts/runs/<date>/` |

Then the rehearsal tools of the cockpit say "Ready for the demo" again. Two rules:

1. **Catalyst wave**: in a rehearsal, stop before the final sign-off and cancel the run. A signed-off wave is locked for good, so a new run starts from the same wave after the Reset.
2. **Everything else** (an interrupted phase, a failed step) is fixed by running the same phase again.

To delete everything instead: `./scripts/demo.ps1 -Phase Teardown`.

## Learn more

| To know | Read |
|---|---|
| The demo, scene by scene | [02-demo-flow.md](docs/02-demo-flow.md) |
| Where each SQL skill is used | [03-sql-skills.md](docs/03-sql-skills.md) |
| What is deployed, and what it costs | [01-architecture.md](docs/01-architecture.md) |
| The cockpit | [04-cockpit.md](docs/04-cockpit.md) |
| The preparation, two days before | [06-preparation.md](docs/06-preparation.md) |
| Where we are | [07-progress.md](docs/07-progress.md) |

## Cockpit buttons

<sub>At the bottom of the cockpit, under "Rehearsal tools". Each button runs one phase of <code>scripts/demo.ps1</code>, the same as in a terminal, one at a time; each one can run again safely.</sub>

| <sub>Demo environment</sub> | <sub>What it does</sub> |
|---|---|
| <sub>**Check**</sub> | <sub>Reads Azure, then looks inside the VMs: SQL Server, the old website, the appliance (about a minute). The checks of the same drawer say whether the demo is ready.</sub> |
| <sub>**Refresh**</sub> | <sub>Reads Azure and the result files again, without looking inside the VMs. The cockpit also does it by itself while the page is open.</sub> |
| <sub>**Start**</sub> | <sub>Starts the VMs and SQL Managed Instance, and puts back the Bastion access when the tenant governance has removed it.</sub> |
| <sub>**Stop**</sub> | <sub>Stops what is billed by the hour: the VMs and SQL Managed Instance. Nothing is deleted.</sub> |
| <sub>**Reset**</sub> | <sub>Puts the demo back at its starting point: old website online, SQL Managed Instance empty, "coming soon" page on the new website ([Play it again](#play-it-again)).</sub> |

| <sub>Wave steps by script, in order</sub> | <sub>What it does</sub> |
|---|---|
| <sub>**Prepare**</sub> | <sub>Closes the technical prerequisites before the wave (Entra role and logins, network paths, access to the backups) and keeps the evidence.</sub> |
| <sub>**Evidence**</sub> | <sub>Turns that evidence into the input of <code>generate-migration-prerequisite-plan</code>, in <code>artifacts/03-evidence/</code>. Reads files only.</sub> |
| <sub>**Freeze**</sub> | <sub>Starts the planned downtime: maintenance page on the old website, background activity stopped.</sub> |
| <sub>**Backup**</sub> | <sub>Final full backups of both databases, with checksum, sent to the private storage.</sub> |
| <sub>**Restore by LRS (rehearsal)**</sub> | <sub>Restores these backups on SQL Managed Instance with the Log Replay Service, for rehearsals only (<code>DEMO_REHEARSAL_GO=1</code>): LRS needs the FULL recovery model (Microsoft documentation) and the databases run in SIMPLE. The demo migrates with the method of step 3, in the Catalyst wave.</sub> |
| <sub>**Switch over**</sub> | <sub>Connects the new website to SQL Managed Instance with its managed identity, and removes the "coming soon" page.</sub> |
| <sub>**Validation**</sub> | <sub>Files the data check of step 6: the report of the validation skill, or the same row counts by script.</sub> |