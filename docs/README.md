# Documentation

In short: everything you need to understand, prepare and run the "Contoso SQL 2014 → Azure" demo. New here? Start with [the demo in one page](../README.md).

## Contents

| File | Content |
|---|---|
| [00-plan.md](00-plan.md) | The approved plan, on one page |
| [01-architecture.md](01-architecture.md) | What is deployed, the private network, sizes and costs |
| [02-demo-flow.md](02-demo-flow.md) | The demo, step by step |
| [03-sql-skills.md](03-sql-skills.md) | Where the Microsoft SQL plugin skills are used |
| [04-cockpit.md](04-cockpit.md) | The local tracking page |
| [05-operations.md](05-operations.md) | Run, re-run, stop, reset, delete |
| [06-preparation.md](06-preparation.md) | The preparation steps, two days before: all scripted, one sign-in |
| [07-progress.md](07-progress.md) | What is built and tested, what is left, the open risks |
| [08-cutover-runbook.md](08-cutover-runbook.md) | Acceptance criteria, validation plan, rollback, evidence register |
| [report/migration-report.md](report/migration-report.md) · [PDF](report/migration-report.pdf) | Sample project report from the 5 December 2026 live run (8 min 47 s cutover, 12 min 45 s freeze to validated, 23,814 rows matched, all 6 steps and diagrams) |
| [report/migration-plan.md](report/migration-plan.md) · [PDF](report/migration-plan.pdf) | Global project migration plan (`CONTOSO-AZMIG-2026`) for a Microsoft Solutions Partner: governance/RACI, recommendation output, 4-week WBS & Gantt schedule, 21 prerequisites, Catalyst / Modernize CLI / DMS runbooks, RAID risks and rollback |
| [adr/](adr/) | Architecture decisions, one per file (0001 region, 0002 VM sizes, 0003 private network, 0004 free SQL MI, 0005 Modernize on the PC, 0006 tenant governance, 0007 appliance without the Azure agent, 0008 website code repositories, 0009 Catalyst by script) |

## Conventions

Write in plain English with short sentences and one topic per numbered file (`NN-topic.md`), starting each file with its title and an "In short" line. Keep architecture decisions in `adr/NNNN-title.md` (Context, Decision, Consequences). Draw text diagrams in Mermaid; export the architecture figures (before, during, after) from the cockpit to `docs/media/` ([04-cockpit.md](04-cockpit.md)).

Never commit subscription IDs, user UPNs, public host names, or secrets in documentation. Real values stay in `.env` and `.state/` (git-ignored); only demo account names and private IP addresses belong in docs. Update the matching document in the same commit whenever behavior changes.
