# The tracking page (cockpit)

In short: a local web page that shows, in pictures, where the demo stands: the 6 steps and the architecture before, during and after the migration. The details stay in drawers, closed until needed. Nothing is exposed to the Internet.

## Start it

```powershell
node cockpit/server.js
```

- **Rehearsal**: `http://localhost:8080`, with the action buttons.
- **Presentation**: `http://localhost:8080/?mode=present`, read only, slightly larger.
- **Security**: the page only listens on the local machine, refuses calls coming from other sites, and never offers to delete the demo.

## What it shows, from top to bottom

| Part | What you see | Where it comes from |
|---|---|---|
| Header | The README banner, with "Ready for the demo" on it, or the checks that still fail | The checks of the `Status` phase |
| The 6 steps | One circle per step, coloured by tool (blue Catalyst, grey Modernize CLI, green SQL skills), with a tick when done and a pulse on the current one. Click a step to read what happens and where to look, with the buttons to open it | The steps of the `Status` phase |
| Architecture | Three tabs: **Before** (the server at Contoso and its problems), **During the migration, live** (every part of the demo, with its state and the numbered flows of the 6 steps), **After** (Azure and what it brings). Clicking a step highlights its flows | `cockpit/public/architecture.js`, with the official Azure architecture icons |
| Open | Catalyst, the results, the code repository, the pull request, the new website, how to reach the old one, the resource group | The `Status` phase |
| Results | A wide window: the outputs of the skills and tools grouped by step (code analysis, recommendation, prerequisite plans, evidence register, modernization plan, validations), rendered like on GitHub. The raw JSON files are folded at the end. The "Results" button of a step opens its own result | `artifacts/` |
| Drawer "Prerequisites and migration run" | **Ready to migrate?**: the verdict of the prerequisite plan, then one tile per prerequisite (proven, not applicable, waiting for Catalyst, waiting for a sign-off; hover a tile for its evidence). **Migration run**: freeze, backup, restore, switch-over, check and rollback, with their times, live during the demo, otherwise the last rehearsal. Closed, it shows a one-line summary | `artifacts/03-evidence/register.json` (`Evidence` phase); `artifacts/05-*`, `06-*` or the last folder of `artifacts/runs/` |
| Drawer "Rehearsal tools" | The checks still to fix (the others fold into one line), the environment actions (Check, Refresh, Start, Stop, Reset), the wave steps by script (Prepare, Evidence, Freeze, Backup, Restore as a fallback, Switch over, Validation), and the log of the running action | Hidden in presentation mode |

## How it knows

- **Its source**: `.state/status.json`, written by `scripts/demo.ps1 -Phase Status`. This phase queries Azure and Catalyst, and reads the results in `artifacts/`.
- **Refresh**: the cockpit runs `Status` every 60 seconds, which only looks at the Azure side. The page reads the state every 5 seconds.
- **Check**: runs `Status -Deep`, which also looks inside the VMs (SQL Server, old website, appliance). About one minute.
- **Wave steps**: the presenter runs one, then marks the matching manual step as done in the Catalyst wave. Freeze and Reset ask for a confirmation.

## Design

- **Language**: Microsoft Fluent 2: its colours, type and shapes. Light only: it projects better. No build step, and one library kept in the repository: [marked](https://github.com/markedjs/marked) (MIT), which renders the results. Raw HTML inside a result is shown as text.
- **Icons**: Fluent UI System Icons for the page (`icons.svg`), and the official Azure architecture icons for the diagrams (`azure-icons.svg`), used as Microsoft allows for architecture diagrams. GitHub marks come from Simple Icons.
- **Motion**: only to show state (the current step, the flows in progress), and turned off when the system asks for reduced motion.

## Maintain it

| Task | Command |
|---|---|
| Change the page icons | `./cockpit/tools/build-icons.ps1` |
| Change the Azure icons | `./cockpit/tools/build-azure-icons.ps1` |
| Change a diagram | Edit `cockpit/public/architecture.js`, then export it for the docs with `python cockpit/tools/export-diagrams.py`, cockpit running |
| Check the page after a change | `python cockpit/tools/check-cockpit.py`, cockpit running: every icon really painted (pixels, not only sizes), no overlap in the diagrams, no horizontal scroll |

The exported diagrams, in `docs/media/`, are the ones shown in the [README](../README.md).
