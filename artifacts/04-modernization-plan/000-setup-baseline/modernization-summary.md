# Modernization Summary — 000-setup-baseline

| Field | Value |
|---|---|
| TaskId | 000-setup-baseline |
| Project | ContosoOrders |
| Phase | 1 — Setup Baseline (integration-tester) |
| Migration scope | Migrate ContosoOrders database access from a SQL Server SQL login (System.Data.SqlClient, password in Web.config) to Azure SQL Managed Instance `fgicat-sqlmi-pl7gxq` with Microsoft Entra managed identity, hosted on Azure App Service (Windows) |
| Source revision | `12098e5` |
| Snapshot | `000-setup-baseline/snapshot/ContosoOrders/` and `snapshot/ContosoOrders.sln` |
| Created at | 2026-12-05 |

## finalStatus

`failed`

## successCriteriaStatus

| Criterion | Value | Notes |
|---|---|---|
| passBuild | true | MSBuild 17 (Visual Studio 2022 Build Tools, located via vswhere) `/t:Restore`, then `/t:Rebuild /p:Configuration=Debug` on the snapshot. Exit code 0. Target .NET Framework 4.7.2. |
| generateNewUnitTests | not applicable | Phase 1 produces no test code. The frozen spec is written instead. |
| passUnitTests | false | The repository has no unit test project. Zero tests exist and zero tests run, so the criterion cannot be met in Phase 1. |

## summary

- Snapshot of `ContosoOrders/` and `ContosoOrders.sln` was taken into `000-setup-baseline/snapshot/`. Production source was not modified.
- The module is `web`, the only module. It is in scope because it is the sole consumer of the migrated database.
- The frozen behavior spec was written under `ContosoOrders/test/test-cases/`:
  - `test-cases.md` has 19 cases (TC-WEB-001 to TC-WEB-019) covering the four HTTP entry points: Index (`/` and `/Home/Index`), Create (`POST /Home/Create`), History (`/Home/History/{id}`), and Health (`/Home/Health`). Each entry point has happy-path, failure, and boundary or special-input cases, except Health, which takes no input and has no boundary case.
  - `infra-decision-table.md` has Integration Test Environment `real`. Two `real` rows with `managed-identity` cover SQL MI `fgicat-sqlmi-pl7gxq`: the `ContosoOrders` database and the `ContosoArchive` database. Both have `Infra Match = Yes`, per `.github/modernize/to-azure/infra/infra-config.md`.
  - `testdata/` holds inputs (`.form`), expectations (oracle SQL, page-structure JSON, health JSON, redirect JSON), configuration (target environment, failure-injection override with no secret), and seed-data preconditions.
- Validation: every `testdata/` reference in the spec resolves to a file on disk. No banned phrasings. The Coverage Gate passes for every entry point.
- No `*BaselineIT` test code was produced. No `rulebook-evidence.md` was created. No Azure CLI or Azure resource command was run, and the managed instance and App Service were not contacted.
- Pre-migration behavior could not be captured live. The current code uses a SQL login, and SQL MI accepts Entra authentication only, so the spec was derived from the source code. The post-migration auth method is recorded in the decision table.

## failureReason

The success criterion `passUnitTests=true` cannot be met in Phase 1. The repository has no unit test project, and Phase 1 produces no test code, so zero unit tests run. Decision needed: either accept the frozen spec as the Phase 1 deliverable and treat passUnitTests as not applicable, or add a unit test project first.

Other items to confirm before the first verify run:

- The anti-forgery failure response (TC-WEB-010) is expected to be HTTP 500 under `customErrors RemoteOnly`. This comes from reading the code and is not verified against a running app.
- Column `dbo.OrderLines.Quantity` is inferred from the `@Quantity` parameter of `dbo.usp_CreateOrder`. The live schema must confirm it (precondition P5).
- Failure-injection cases point a local copy at a closed endpoint. This is a documented alternate configuration, not a mock. Confirm that this is acceptable under the re-freeze rule.
- The SQL MI subscription ID and resource group are still pending in `infra-config.md`.
