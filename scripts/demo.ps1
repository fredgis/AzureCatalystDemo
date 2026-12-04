#Requires -Version 7.2
<#
.SYNOPSIS
    Single entry point of the "Contoso SQL 2014 → Azure" demo (SQL skills + Azure Catalyst + Modernize CLI).

.DESCRIPTION
    Every phase is idempotent: running it again checks the state, acts only when needed,
    and prints OK (already in place), SKIP (not applicable) or DONE (just done).

.EXAMPLE
    ./scripts/demo.ps1 -Phase Bootstrap
    ./scripts/demo.ps1 -Phase Infra
    ./scripts/demo.ps1 -Phase Status -Deep
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Bootstrap', 'Infra', 'Source', 'App', 'Catalyst', 'Appliance', 'Status', 'Start', 'Stop',
        'Deploy', 'Prepare', 'Freeze', 'Backup', 'Restore', 'Cutover', 'Validation', 'Evidence', 'Reset', 'Teardown')]
    [string]$Phase,

    # Status: also check inside the VMs (SQL Server, legacy site, appliance), about one minute.
    [switch]$Deep
)

. (Join-Path $PSScriptRoot 'lib\common.ps1')
$config = Import-DemoConfig
if ($Deep) { $env:DEMO_STATUS_DEEP = '1' }

$phaseScript = Join-Path $PSScriptRoot ("phases\{0}.ps1" -f $Phase.ToLowerInvariant())
if (-not (Test-Path -LiteralPath $phaseScript)) { throw "Phase not implemented yet: $Phase" }

& $phaseScript -Config $config
