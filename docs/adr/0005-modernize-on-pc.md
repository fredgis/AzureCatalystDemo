# ADR 0005: the Modernize CLI runs on the presenter's PC

In short: no developer VM. The Modernize CLI and the website build run on the PC.

## Context

- **Build**: the Modernize CLI must build the website, an ASP.NET MVC 5 project on .NET Framework 4.7.2, to validate its changes.
- **Cost and simplicity**: one more VM costs money and complicates the demo.

## Decision

On the presenter's PC, we install:
- the Modernize CLI (`winget install GitHub.Copilot.modernization.agent`);
- the Visual Studio Build Tools, with the web build tools and the .NET Framework 4.7.2 targeting pack.

## Consequences

- **Cost**: no extra VM.
- **PC**: a few gigabytes of tools to install.
- **Launcher**: the Modernize CLI runs through `scripts/modernize.ps1`, which handles two issues seen on this PC:
  - started from a Copilot CLI session, the Modernize CLI picks that session's newer Copilot CLI (`COPILOT_CLI_PATH`) and stops on an SDK protocol version mismatch: the launcher clears the `COPILOT_*` variables;
  - on the corporate network, nuget.org is blocked and the Modernize CLI cannot install .NET AppCAT: the launcher installs it from the enabled internal NuGet feed.
- **Reports**: the Modernize CLI keeps its reports out of git in the application repository. The launcher copies them to `artifacts/02-code-insights/`, with the local path replaced.
