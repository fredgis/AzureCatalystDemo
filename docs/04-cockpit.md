# The tracking page (cockpit)

In short: a local web page that shows, in pictures, where the demo stands: the 6 steps and the architecture before, during and after the migration. The details stay in drawers, closed until needed. Nothing is exposed to the Internet.

![The cockpit: the 6 steps and the architecture live](media/cockpit.png)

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
| Header | The README banner, and under it how fresh the state is: green "Live, updated 20 s ago", blue while the cockpit reads Azure again, amber when the state is late (hover it for the reason). Whether the demo is ready is not shown here, only in the "Rehearsal tools" drawer: the stage page stays about the demo | The `Status` phase |
| The 6 steps | One circle per step, coloured by tool (blue Catalyst, grey Modernize CLI, green SQL skills), with a tick when done and a pulse on the current one. Click a step to read what happens and where to look, with the buttons to open it. The steps follow each other: one is done only once the previous ones are, so a result kept from a rehearsal for a later step reads "Rehearsed" until the journey gets there | The steps of the `Status` phase |
| Architecture | Four tabs: **Before** (the server at Contoso and its problems), **During the migration, live** (every part of the demo, with its state and the numbered flows of the 6 steps), **After** (Azure and what it brings), and **Tools & roles** (a visual summary of the three complementary layers: Azure Catalyst, Modernize CLI and SQL skills, plus when to use Catalyst alone vs. Modernize CLI vs. both for the web application). The flows follow the steps too: done behind the current step, live on it, not drawn after it. Clicking a step highlights its flows | `cockpit/public/architecture.js`, `cockpit/public/index.html`, with the official Azure architecture icons |
| Open | Catalyst, the results, the live CLI panel, the code repository, the pull request, the new website, how to reach the old one, the resource group | The `Status` phase |
| Results | A wide window: the outputs of the skills and tools grouped by step (code analysis, recommendation, prerequisite plans, evidence register, modernization plan, validations), rendered like on GitHub. The raw JSON files are folded at the end. An output whose step is no longer current in the register of the chain (its input changed, or it was made in a rehearsal) is folded under "Out of date (earlier chain)" and, once opened, says which run replaces it. The "Results" button of a step opens its own result | `artifacts/`, `artifacts/chain.json` |
| Drawer "Prerequisites and migration run" | **Ready to migrate?**: the verdict of the prerequisite plan, then one tile per prerequisite, in the state the skill gave it in its latest plan (confirmed, not applicable, reported, not established yet, missing): the cockpit shows the output of the skill, never its own judgement. Hover a tile, or focus it with the keyboard, to see its short name, the text of the skill, its owner, the evidence the skill accepted, and what is still expected. Under the tiles, what is still open, by owner. Only a plan that is the current output of the chain is shown: until step 3 has produced one from the current recommendation, the panel says so, and the earlier plan stays in the results under "Out of date (earlier chain)". **Migration run**: freeze, backup, restore, switch-over, check and rollback, with their times, live during the demo, otherwise the last rehearsal, in grey. Closed, it shows a one-line summary | `artifacts/03-prerequisite-plan-with-evidence.json` (or the first plan), with the evidence records of the `Evidence` phase; `artifacts/05-*`, `06-*` or the last folder of `artifacts/runs/` |
| Drawer "Rehearsal tools" | Closed, whether the demo is ready: "Ready for the demo", or "Not ready" with the number of checks to fix. Open, the checks still to fix (the others fold into one line), the environment actions (Check, Refresh, Start, Stop, Reset), the wave steps by script (Prepare, Evidence, Freeze, Backup, Restore by LRS for rehearsals only, Switch over, Validation), and the log of the running action | Hidden in presentation mode |

## Live CLI

The **Live CLI** button, or the CLI button of steps 2 to 4, opens a terminal panel on the right of the page, for the tools the audience should see at work. Drag its left edge (or use the arrow keys on it) to change its width; the width is kept.

- **Two tabs**: Copilot CLI with the SQL skills, and the Modernize CLI. Each step has its commands, in `config/cli-presets.json`: the code analysis (step 2), the three skill runs of step 3 (recommendation, plan from the recommendation, plan with the evidence), the modernization plan and its execution (step 4).
- **Inputs from the steps before**: a command first builds its input from the outputs before it (`before` in the same file: `scripts/build-input.ps1`, or the Evidence phase). When an output is missing, it stops there and names the step to run first ([the chain](02-demo-flow.md#the-chain-each-step-reads-what-the-steps-before-produced)).
- **Run live** shows the output as it comes. A Copilot CLI prompt can be edited first. Copilot CLI runs with Claude Haiku 5.5 by default (`copilotModel` in the same file): the skills run well with it, for fewer AI credits.
- **Replay the rehearsal** plays the last successful run again, in 30 seconds at most, for what is too long on stage: the execution of the modernization plan (about 20 minutes, which opens a pull request) is replay only.
- **Stop** ends a run; **Open the result** opens the file the command writes, in the results window.
- After a Copilot CLI run, a question box goes on with the same conversation, for the questions of the audience.
- Runs go through `scripts/cli-run.ps1`. The last successful run of each command is kept in `.state/cli-runs/`, outside Git.

## How it knows

- **Its source**: `.state/status.json`, written by `scripts/demo.ps1 -Phase Status`. This phase queries Azure and Catalyst, and reads the results in `artifacts/`.
- **Refresh, automatic**: nothing to press, during the rehearsal or on stage.
  - The cockpit runs `Status` (Azure side only) in the background, beside the actions, so a button is never refused because of it: every 60 seconds, every 15 seconds while an action or a migration run is under way, right after each action, and a few seconds after a result file changes in `artifacts/`. It pauses when no page has been open for 3 minutes, and starts again when one opens. `COCKPIT_REFRESH_SECONDS` and `COCKPIT_REFRESH_BUSY_SECONDS` change the two intervals; `0` turns the background refresh off.
  - The page reads the state every 5 seconds (every 30 when its tab is hidden, at once when it comes back) and redraws only what changed, so a tooltip stays open.
  - An open results window updates by itself: new files join the list, and the open one is redrawn in place if it changed.
  - When the page code changes, the page reloads itself, back on the same tab, drawers and scroll position; if a result is open, it waits until the window closes.
  - The **Refresh** button asks for a background refresh at once.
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
