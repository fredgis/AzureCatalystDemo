#Requires -Version 7.2
<#
.SYNOPSIS
    Runs one step of the live CLI panel of the cockpit: a Copilot CLI prompt, or a Modernize CLI command.

.DESCRIPTION
    Started by the cockpit server, which streams the output into the panel. Copilot CLI runs without a
    terminal (-p): the prompt comes from a file, so quotes and line breaks reach it intact. -Resume carries on
    the conversation of a previous run, by the session id that Copilot CLI prints at the end of each run
    (--continue would take the most recent session of the PC, which may be another one). Commands run from
    the repository root.
    A Copilot CLI session passes COPILOT_* variables to its child processes; they are cleared so that the
    CLI started here behaves like one started by the presenter.
    -Before runs first, in its own process: it builds the input of the step from the outputs of the steps
    before it (scripts/build-input.ps1). When it fails, the step does not run.

.EXAMPLE
    ./scripts/cli-run.ps1 -Tool copilot -PromptFile .state/cli-prompt.txt
    ./scripts/cli-run.ps1 -Tool command -Command './scripts/modernize.ps1 assess --source . --format markdown --no-tty'
#>
param(
    [Parameter(Mandatory)][ValidateSet('copilot', 'command')][string]$Tool,
    [string]$PromptFile,
    [string]$Command,
    [string]$Resume,
    # Copilot CLI model of the panel (config/cli-presets.json, copilotModel). Empty: the CLI default.
    [string]$Model,
    [string]$Before
)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
Get-ChildItem env: | Where-Object Name -like 'COPILOT_*' | ForEach-Object { Remove-Item -LiteralPath "env:$($_.Name)" }
$env:NO_COLOR = '1'

if ($Before) {
    & pwsh -NoProfile -Command $Before
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    Write-Host ''
}

if ($Tool -eq 'copilot') {
    $prompt = Get-Content -Raw -LiteralPath $PromptFile
    $copilotArgs = @('-p', $prompt, '--allow-all-tools', '--no-color')
    if ($Resume) { $copilotArgs += "--resume=$Resume" }
    if ($Model) { $copilotArgs += @('--model', $Model) }
    & copilot @copilotArgs
    exit $LASTEXITCODE
}

Invoke-Expression $Command
exit $(if ($null -ne $LASTEXITCODE) { $LASTEXITCODE } else { 0 })
