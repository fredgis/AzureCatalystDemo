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
