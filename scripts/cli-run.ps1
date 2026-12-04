#Requires -Version 7.2
<#
.SYNOPSIS
    Runs one step of the live CLI panel of the cockpit: a Copilot CLI prompt, or a Modernize CLI command.

.DESCRIPTION
    Started by the cockpit server, which streams the output into the panel, or from a terminal with -Preset alone.
    Copilot CLI runs without a terminal (-p): the prompt comes from a file, so quotes and line breaks reach it
    intact. -Resume carries on the conversation of a previous run, by the session id that Copilot CLI prints at
    the end of each run (--continue would take the most recent session of the PC, which may be another one).
    Commands run from the repository root.
    A Copilot CLI session passes COPILOT_* variables to its child processes; they are cleared so that the
    CLI started here behaves like one started by the presenter.
    -Before runs first, in its own process: it builds the input of the step from the outputs of the steps
    before it (scripts/build-input.ps1). When it fails, the step does not run.
    -Preset names the step in config/cli-presets.json: when it succeeds, what it read and what it wrote go to the
    register of the chain (artifacts/chain.json), which the next steps check before they read its outputs.

.EXAMPLE
    ./scripts/cli-run.ps1 -Preset recommend
    ./scripts/cli-run.ps1 -Tool command -Command './scripts/modernize.ps1 assess --source . --format markdown --no-tty'
#>
param(
    [ValidateSet('copilot', 'command')][string]$Tool,
    [string]$PromptFile,
    [string]$Command,
    [string]$Resume,
    # Copilot CLI model of the panel (config/cli-presets.json, copilotModel). Empty: the CLI default.
    [string]$Model,
    [string]$Before,
    [string]$Preset
)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
. (Join-Path $PSScriptRoot 'lib\common.ps1')
Get-ChildItem env: | Where-Object Name -like 'COPILOT_*' | ForEach-Object { Remove-Item -LiteralPath "env:$($_.Name)" }
$env:NO_COLOR = '1'

$step = $null
if ($Preset) {
    $presets = Get-Content -Raw -LiteralPath 'config/cli-presets.json' | ConvertFrom-Json -Depth 10
    $step = @($presets.presets | Where-Object { $_.id -eq $Preset }) | Select-Object -First 1
    if (-not $step) { throw "Unknown step: $Preset (config/cli-presets.json)." }
    # From a terminal, -Preset alone runs the step as the panel does.
    $has = { param([string]$Name) [bool]$step.PSObject.Properties[$Name] }
    if (-not $Tool) { $Tool = $(if ($step.tool -eq 'copilot') { 'copilot' } else { 'command' }) }
    if ($Tool -eq 'command' -and -not $Command -and (& $has 'command')) { $Command = $step.command }
    if ($Tool -eq 'copilot' -and -not $PromptFile) {
        $PromptFile = Join-Path (Get-StateDir) 'cli-prompt.txt'
        Set-Content -LiteralPath $PromptFile -Value $step.prompt -Encoding utf8
    }
    if (-not $Before -and (& $has 'before')) { $Before = $step.before }
    if ($Tool -eq 'copilot' -and -not $Model -and $presets.PSObject.Properties['copilotModel']) { $Model = $presets.copilotModel }
}
if (-not $Tool) { throw 'Give -Preset, or -Tool with -PromptFile or -Command.' }

if ($Before) {
    & pwsh -NoProfile -Command $Before
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    Write-Host ''
}

# What the step reads, as it is when the step starts (its input has just been built).
$read = @{}
if ($step -and $step.PSObject.Properties['inputs']) { foreach ($i in $step.inputs) { $read[$i] = Get-ChainFileHash $i } }

$global:LASTEXITCODE = 0
if ($Tool -eq 'copilot') {
    $prompt = Get-Content -Raw -LiteralPath $PromptFile
    $copilotArgs = @('-p', $prompt, '--allow-all-tools', '--no-color')
    if ($Resume) { $copilotArgs += "--resume=$Resume" }
    if ($Model) { $copilotArgs += @('--model', $Model) }
    & copilot @copilotArgs
}
else { Invoke-Expression $Command }
$code = $LASTEXITCODE

if ($code -eq 0 -and $step -and $step.PSObject.Properties['outputs']) {
    $missing = @($step.outputs | Where-Object { -not (Test-Path -LiteralPath $_ -PathType Leaf) })
    if ($missing) {
        Write-Attention "The step did not write $($missing -join ', '): nothing is recorded in the chain."
        exit 1
    }
    Save-ChainStep $Preset $read @($step.outputs)
    Write-Host ''
    Write-Done "Recorded in the chain (artifacts/chain.json): $($step.outputs -join ', ')"
}
exit $code
