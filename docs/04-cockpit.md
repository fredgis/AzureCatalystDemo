# The tracking page (cockpit)

In short: a local web page that shows where the demo stands and opens the right screen at the right time. Nothing is exposed to the Internet.

## What it shows

- **Local**: the page opens on `http://localhost:8080`.
- **The 6 steps**: each one shows "done", "current" or "next", with its result in one sentence.
- **The buttons** open the right screen: Catalyst, the skill results, the new website, and how to reach the old website.
- **At the top**, the "Ready for the demo" indicator, computed from automatic checks.
- **At the bottom**, the rehearsal actions: Check, Refresh, Start, Stop and Reset.
- **Below them**, the wave steps done by script: Prepare, Freeze, Backup, Restore (fallback when the wave does not migrate the databases), Cutover and Validation. The presenter runs one, then marks the matching manual step as done in the Catalyst wave.

```
Contoso SQL 2014 → Azure                                  Ready for the demo: yes
──────────────────────────────────────────────────────────────────────────────
1 Discover    2 Read code     3 Decide     4 Code     5 Migrate    6 Check
done          done            current      next       next         next
──────────────────────────────────────────────────────────────────────────────
[Catalyst]  [Skill results]  [New website]  [Old website]  [Resource group]
                                        [Check]  [Refresh]  [Start]  [Stop]  [Reset]
Wave steps by script:   [Prepare] [Freeze] [Backup] [Restore (fallback)] [Cutover] [Validation]
```

## Start it

```powershell
node cockpit/server.js
```

- **Rehearsal**: `http://localhost:8080`. Rehearsal and wave-step buttons, with the log of the running action. Freeze and Reset ask for a confirmation.
- **Presentation**: `http://localhost:8080/?mode=present`. Read only, no action buttons.
- **Security**: the page only listens on the local machine, refuses calls coming from other sites, and does not offer to delete the demo.

## How it knows

- **Its source**: it reads `.state/status.json`, written by `scripts/demo.ps1 -Phase Status`. This phase queries Azure and Catalyst, and reads the skill results in `artifacts/`.
- **Refresh**: the cockpit runs `Status` every 60 seconds, which only looks at the Azure side.
- **Check**: runs `Status -Deep`, which also looks inside the VMs (SQL Server, old website, appliance). About one minute.
- **Its role**: it does not replace the tools, it is the common thread.
