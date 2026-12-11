# The tracking page (cockpit)

In short: a local web page that shows, in pictures, where the demo stands: the 6 steps and the architecture before, during and after the migration. The details stay in drawers, closed until needed. Nothing is exposed to the Internet.

![The cockpit: the 6 steps and the architecture live](media/cockpit.png)

## Start it

```powershell
node cockpit/server.js
```

Open `http://localhost:8080` for rehearsal (with action buttons) or `http://localhost:8080/?mode=present` for presentation mode (read-only, slightly larger type). The server binds only to `127.0.0.1`, rejects cross-origin calls, and never exposes `Teardown`.

## What it shows, from top to bottom

| Part | What you see | Where it comes from |
|---|---|---|
| Header | The README banner, and under it how fresh the state is: green "Live, updated 20 s ago", blue while the cockpit reads Azure again, amber when the state is late (hover it for the reason). Demo readiness stays in the "Rehearsal tools" drawer so the stage view stays focused on the demo | The `Status` phase |
| The 6 steps | One circle per step, coloured by tool (blue Catalyst, charcoal Modernize CLI, teal SQL skills), with a tick when done and a focus ring on the current step. Click a step to read what happens and where to look, with direct buttons. Steps unlock in sequence so results kept from a rehearsal wait until the demo reaches them | The steps of the `Status` phase |
| Architecture | Seven tabs: **Before** (the Contoso server and its risks), **During the migration, live** (live environment state and numbered flows for all 6 steps), **After** (Azure PaaS target), **Tools & roles** (three-layer division, a swimlane of who runs each step, and the web-app source-code split), **Data flow** (per step: what it reads from outside the chain, what it writes, and which later steps read it; arrows follow the live step states), **Buttons & actions** (reference for cockpit buttons and rehearsal phases), and **Migration report** (inline viewer + PDF/Markdown download for both the **Migration report** and the **Global migration plan**). Flows match the active step; clicking a step highlights its flows | `cockpit/public/architecture.js`, `cockpit/public/dataflow.js`, `cockpit/public/index.html`, `docs/report/`, official Azure icons |
| Open | Catalyst, Results, Live CLI, Code repository, Pull request, New website, Old website instructions, Resource group | The `Status` phase |
| Results | Centered 6-step selector across the top matching the main track, with a coloured per-step file list on the left showing only the latest current output per step (code analysis, recommendation, prerequisite plans, evidence register, modernization plan, validation report). Out-of-date files and old rehearsal folders stay hidden; raw JSON files fold at the bottom | `artifacts/`, `artifacts/chain.json` |
| Drawer "Prerequisites and migration run" | **Ready to migrate?**: the prerequisite plan verdict plus one tile per prerequisite in the state reported by the skill (confirmed, not applicable, reported, not established yet, missing). Hover or focus a tile for its name, skill text, owner, accepted evidence, and remaining expectation. **Migration run**: freeze, backup, restore, switch-over, check, and rollback with live timestamps (or grey timestamps from the last rehearsal). Closed, it shows a one-line summary | `artifacts/03-prerequisite-plan-with-evidence.json` (or `03-prerequisite-plan.json`), `artifacts/03-evidence/`, `artifacts/05-*`, `06-*` |
| Drawer "Rehearsal tools" | Closed, shows "Ready for the demo" or the count of checks to fix. Open, lists failing checks first, environment controls (Check, Refresh, Start, Stop, Reset), wave step scripts (Prepare, Evidence, Freeze, Backup, Restore (DMS offline), Switch over), and the live command log | Hidden in presentation mode |

## Live CLI

Click **Live CLI**, or the CLI button on Steps 2 to 6, to open the terminal drawer on the right. Drag its left edge (or use arrow keys on the handle) to resize it; the browser saves the width.

The panel has two tabs: Copilot CLI (SQL skills) and Modernize CLI. All seven presets live in `config/cli-presets.json`: code analysis (Step 2), recommendation and initial prerequisite plan (Step 3), modernization plan and execution (Step 4), Go decision prerequisite plan with evidence (Step 5), and post-migration data validation (Step 6). Each preset runs its `before` hook (`scripts/build-input.ps1`, `Evidence`, or `Validation` snapshot collection) and stops if an upstream output is missing ([the chain](02-demo-flow.md#the-chain-each-step-reads-what-the-steps-before-produced)).

Click **Run live** to stream output in real time (Copilot prompts are editable before running and default to `claude-haiku-5.5` via `copilotModel`). Click **Replay the rehearsal** to replay the last recorded run in under 30 seconds for long commands such as Step 4 execution (~20 minutes). **Stop** cancels an active run, **Open the result** opens the generated file in Results, and the question input below Copilot runs continues the same conversation for audience questions. Execution goes through `scripts/cli-run.ps1`, saving replays in `.state/cli-runs/` (git-ignored).

## How it knows

The cockpit reads `.state/status.json`, written by `scripts/demo.ps1 -Phase Status`. It refreshes Azure state in the background without blocking action buttons: every 60 seconds when idle, every 15 seconds during an action or migration run, right after any action finishes, and a few seconds after a file changes in `artifacts/`. Refresh pauses after 3 minutes with no open browser tab and resumes when a tab opens (`COCKPIT_REFRESH_SECONDS` and `COCKPIT_REFRESH_BUSY_SECONDS` override the intervals; `0` disables background refresh).

The page polls `/api/status` every 5 seconds (every 30 seconds in a hidden tab) and patches only changed elements so open tooltips stay steady. An open Results dialog updates in place when artifacts change. When page assets change on disk, the browser reloads onto the same tab, drawers, and scroll position once no dialog is open. Use **Refresh** for an immediate Azure check, or **Check** (`Status -Deep`, ~1 minute) to also inspect inside the VMs. **Freeze** and **Reset** prompt for confirmation.

## Design

The cockpit uses Microsoft Fluent 2 tokens in a light theme suited to projectors, with no build step and a single vendored library ([marked](https://github.com/markedjs/marked), MIT, raw HTML escaped as text). UI icons come from Fluent UI System Icons (`icons.svg`), architecture diagrams use official Azure icons (`azure-icons.svg`), and GitHub marks come from Simple Icons. Motion is limited to active loading spinners and active flow arrows during a step, and shuts off under `prefers-reduced-motion`.

## Maintain it

| Task | Command |
|---|---|
| Change the page icons | `./cockpit/tools/build-icons.ps1` |
| Change the Azure icons | `./cockpit/tools/build-azure-icons.ps1` |
| Change a diagram | Edit `cockpit/public/architecture.js`, then export it for the docs with `python cockpit/tools/export-diagrams.py`, cockpit running |
| Check the page after a change | `python cockpit/tools/check-cockpit.py`, cockpit running: every icon really painted (pixels, not only sizes), no overlap in the diagrams, no horizontal scroll |

The exported diagrams, in `docs/media/`, are the ones shown in the [README](../README.md).
