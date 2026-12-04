# Azure Catalyst Demo: Contoso SQL 2014 → Azure

In short: an old SQL Server 2014 server and its website move to Azure. Three Microsoft tools share the work, and each one does a part the others do not.

## Before

![Before: one server at Contoso, with IIS and SQL Server 2014](docs/media/architecture-before.svg)

1. SQL Server 2014 is out of support since July 2024: no more security updates.
2. The website password sits in a file on the server.
3. One server does everything: no high availability, backups by hand.

## After

![After: App Service and SQL Managed Instance on Azure, on a private network](docs/media/architecture-after.svg)

1. SQL Managed Instance: a supported engine, patched and backed up by Azure.
2. No password anywhere: the website signs in with its managed identity.
3. Private network: the database has no public endpoint.
4. Every user signs in with Microsoft Entra ID.

## Who does what

```mermaid
flowchart LR
  S1["1. Discover"]:::catalyst --> S2["2. Read the code"]:::modernize --> S3["3. Decide"]:::skills
  S3 --> S4["4. Adapt the code"]:::modernize --> S5["5. Migrate"]:::catalyst --> S6["6. Check"]:::skills
  classDef catalyst fill:#dbe9f9,stroke:#0f6cbd,color:#0a2e5c
  classDef modernize fill:#eceef1,stroke:#24292f,color:#24292f
  classDef skills fill:#d9f2ef,stroke:#038387,color:#023f40
```

| | Tool | In this demo, it... |
|---|---|---|
| Blue | **Azure Catalyst** (the new Azure Migrate) | finds the server, measures it, and migrates the databases in a "wave" |
| Grey | **Modernize CLI** (GitHub Copilot modernization) | reads the website code, changes it to sign in to Azure SQL without a password, and deploys it |
| Green | **SQL skills** (Microsoft SQL plugin for Copilot CLI) | choose the target, list what must be ready before the move, and check the data after it |

**Why three tools**: the Catalyst portal measures the server and moves the databases. The code changes happen on the developer side, with the Modernize CLI, which sends its analysis back to Catalyst. The skills decide and check, and never change a server. Together, they cover the whole move.

## How it moves

The numbers are the 6 steps below. The demo network is private on both sides, like at a real customer: the "datacenter" is simulated in Azure, joined to the target by a network peering that plays the customer's VPN.

![During the migration: the appliance, Catalyst, the backups and the code, step by step](docs/media/architecture-during.svg)

## The 6 steps, in one sentence each

| Step | What you see |
|---|---|
| 1. Discover | The server, its 2 databases and the website appear in Catalyst. |
| 2. Read the code | Catalyst shows what must change in the website code. |
| 3. Decide | The skills answer: SQL Managed Instance, offline migration. Their checklist says "blocked", then "ready" once the evidence is in. |
| 4. Adapt the code | A pull request: the website now signs in with its own Azure identity, with no password. |
| 5. Migrate | The old website pauses, the databases move, the new website opens and shows "Azure SQL Managed Instance". |
| 6. Check | Same tables and same row counts on both sides. |

## What is automatic, what is manual

- **Automatic**, with `scripts/demo.ps1`: build everything, collect the evidence, pause the old website, back up, switch over, check, and reset.
- **Manual, once**: create the Catalyst project and register the appliance (about 15 minutes, [06-preparation.md](docs/06-preparation.md)).
- **Manual, on stage**: ask the skills in Copilot CLI, and approve the steps of the wave in Catalyst.

A full rehearsal of the migration takes about 10 minutes, and `Reset` puts everything back in 2 minutes.

## Follow it live

A local page shows the 6 steps, what is running, and whether the demo is ready:

```powershell
node cockpit/server.js        # then http://localhost:8080
```

## Build it

```powershell
Copy-Item .env.example .env   # then fill in the subscription and the tenant
./scripts/demo.ps1 -Phase Bootstrap
./scripts/demo.ps1 -Phase Infra
./scripts/demo.ps1 -Phase Source
./scripts/demo.ps1 -Phase App
./scripts/demo.ps1 -Phase Appliance
./scripts/demo.ps1 -Phase Status -Deep
```

Every phase can run again safely: it checks first, and only acts when something is missing.

## Learn more

| To know | Read |
|---|---|
| The whole plan | [docs/00-plan.md](docs/00-plan.md) |
| What is deployed, and what it costs | [docs/01-architecture.md](docs/01-architecture.md) |
| The demo, step by step | [docs/02-demo-flow.md](docs/02-demo-flow.md) |
| Where each SQL skill is used | [docs/03-sql-skills.md](docs/03-sql-skills.md) |
| Every command, and what to do when something fails | [docs/05-operations.md](docs/05-operations.md) |
| Where we are | [docs/07-progress.md](docs/07-progress.md) |

All documents: [docs/](docs/README.md).

## Layout

| Folder | Content |
|---|---|
| `config/` | Demo settings, with no secret |
| `infra/` | Bicep templates |
| `scripts/` | The `demo.ps1` entry point, its phases, the scripts run inside the VMs, and `secret.ps1` |
| `app/` | The original Contoso Orders website (ASP.NET MVC 5, .NET Framework 4.7.2) |
| `cockpit/` | The local tracking page |
| `artifacts/` | The demo results: skill outputs, code analysis, evidence, rehearsals |
| `docs/` | The documentation |
