#Requires -Version 7.2
# Phase Freeze: starts the planned downtime on the customer server (maintenance page, background activity
# stopped), so the databases no longer change before the final backups. Idempotent.
# In the Catalyst wave, this is the "freeze" manual step. Evidence: artifacts/05-freeze.json.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Freeze: planned downtime on the customer server'
Assert-AzLogin $Config | Out-Null
$s = $Config.Settings

$out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-10-freeze' -PassThru -TimeoutSeconds 300 `
    -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\10-freeze.ps1')
$evidence = ($out -split "`n" | Where-Object { $_.Trim().StartsWith('{') } | Select-Object -Last 1) | ConvertFrom-Json
Save-Artifact '05-freeze.json' $evidence

if ($evidence.userSessionsOnDbs -ne 0) { Write-Attention "$($evidence.userSessionsOnDbs) user session(s) still open on the databases" }
Write-Ok "Website in maintenance, background activity $($evidence.activityTask), user sessions on the databases: $($evidence.userSessionsOnDbs)"
