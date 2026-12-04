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
| [report/migration-report.md](report/migration-report.md) · [PDF](report/migration-report.pdf) | Complete executive sample project report from the 4 December 2026 live run (all 6 steps, architecture diagrams, evidence and validation) |
| [adr/](adr/) | Architecture decisions, one per file (0001 region, 0002 VM sizes, 0003 private network, 0004 free SQL MI, 0005 Modernize on the PC, 0006 tenant governance, 0007 appliance without the Azure agent, 0008 website code repositories, 0009 Catalyst by script) |

## Conventions

- **Language**: English, short sentences, no needless jargon.
- **Naming**: one topic per file, numbered in reading order (`NN-topic.md`).
- **Decisions**: in `adr/NNNN-title.md`, with Context, Decision and Consequences.
- **File header**: each file starts with its title and an "In short" line.
- **Diagrams**: Mermaid, inside the Markdown. The architecture figures (before, during, after) are drawn by the cockpit and exported to `docs/media/` ([04-cockpit.md](04-cockpit.md)).
- **No sensitive data**:
  - No subscription ID, real user identity, public host name or secret in the documentation. The demo's own account names and private IP addresses are fine.
  - Real values live in `.env` and `.state/`, which are never committed.
- **Updates**: when a behavior changes, update the matching file in the same commit.
