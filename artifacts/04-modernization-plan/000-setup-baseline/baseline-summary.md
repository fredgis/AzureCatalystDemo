# Baseline Summary — 000-setup-baseline

## Module scope

- Module: `web` (ContosoOrders ASP.NET MVC 5 web application). It is the only module in the repository.
- Scope decision: in scope, because it is the only code that accesses the migrated database (`ConnectionStrings["ContosoOrders"]`).

## Entry-point inventory

| Entry point | Cases |
|---|---|
| `GET /Home/Index` (and `/`) | TC-WEB-001 to TC-WEB-005 |
| `POST /Home/Create` | TC-WEB-006 to TC-WEB-010, TC-WEB-012 |
| `GET /Home/Create` (404 check) | TC-WEB-011 |
| `GET /Home/History/{id}` | TC-WEB-013 to TC-WEB-016 |
| `GET /Home/Health` | TC-WEB-017 to TC-WEB-019 |

## Existing tests and conventions

- Existing integration tests: none. No test project exists in the repository.
- Testing conventions: none found. Phase 3 defines them.

## Case counts by category

| Category | Count | Cases |
|---|---|---|
| happy-path | 4 | TC-WEB-001, 006, 013, 017 |
| boundary | 4 | TC-WEB-003, 007, 008, 014 |
| special-input | 5 | TC-WEB-002, 004, 009, 015, 018 |
| failure | 6 | TC-WEB-005, 010, 011, 012, 016, 019 |

Total: 19 cases.

## Testdata files

- `testdata/README.md`
- `testdata/inputs/`: `create-order-valid.form`, `create-order-quantity-zero.form`, `create-order-quantity-21.form`, `create-order-quantity-text.form`, `create-order-missing-token.form`
- `testdata/expectations/`: `oracle-queries.sql`, `health-response.json`, `index-page-structure.json`, `history-page-structure.json`, `create-redirect.json`
- `testdata/configuration/`: `target-environment.json`, `unreachable-database.json`
- `testdata/seed-data/`: `required-state.json`

## Infra decision table

| Dependency | Infra Match | Decision | Auth |
|---|---|---|---|
| SQL MI `fgicat-sqlmi-pl7gxq`, database `ContosoOrders` | Yes — `.github/modernize/to-azure/infra/infra-config.md` | real | managed-identity |
| SQL MI `fgicat-sqlmi-pl7gxq`, database `ContosoArchive` | Yes — `.github/modernize/to-azure/infra/infra-config.md` | real | managed-identity |

Integration Test Environment: `real`.

## Checklist result

- Freeze gate: passed. Every case has all required fields.
- Coverage gate: passed. Every entry point has happy-path and failure cases. Boundary and special-input are present where the input allows them.
- Banned phrasings: none found.
- Data references: all resolve on disk.

## Git

- Committed: `ContosoOrders/test/test-cases/` only.
- Not committed: `.github/modernize/` (gitignored, except `assessment/`), and the snapshot.
