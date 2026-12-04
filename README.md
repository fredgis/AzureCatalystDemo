# Azure Catalyst Demo: Contoso SQL 2014 → Azure

An end-to-end demo: a SQL Server 2014 server and its website move to Azure.

- **Azure Catalyst** discovers, assesses and migrates the database.
- **The Modernize CLI** adapts and deploys the website.
- **The Microsoft SQL plugin skills** decide on the target and check the result.

## Get started

```powershell
Copy-Item .env.example .env   # then fill in the subscription and the tenant
./scripts/demo.ps1 -Phase Bootstrap
./scripts/demo.ps1 -Phase Infra
./scripts/demo.ps1 -Phase Source
./scripts/demo.ps1 -Phase App
./scripts/demo.ps1 -Phase Appliance
./scripts/demo.ps1 -Phase Status -Deep
node cockpit/server.js        # then http://localhost:8080
```

## Documentation

Everything is in [docs/](docs/README.md). Start with [the plan](docs/00-plan.md).

## Layout

| Folder | Content |
|---|---|
| `config/` | Demo settings, with no secret |
| `infra/` | Bicep templates |
| `scripts/` | The `demo.ps1` entry point, its phases, the scripts run inside the VMs, and `secret.ps1` |
| `app/` | The Contoso Orders website (ASP.NET MVC 5, .NET Framework 4.7.2) |
| `cockpit/` | The local tracking page (Node, no dependency) |
| `artifacts/` | The demo results: SQL skills, code analysis |
| `docs/` | The documentation |
