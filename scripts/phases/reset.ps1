#Requires -Version 7.2
# Phase Reset: puts the demo back in its starting state, without redeploying anything.
#   - SQL MI: the migrated databases are deleted (a restore in progress is stopped).
#   - Customer server: website back online, background activity restarted.
#   - App Service: the "coming soon" page is back.
#   - Evidence of the run (artifacts/05-*, artifacts/06-*) moves to artifacts/runs/<date>/, so it stays
#     in the repository. The analysis results (code insights, skill outputs) are kept.
# The website identity login, its connection string and the modernized code stay in place: the next
# cutover only reconnects them. Idempotent.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Reset: back to the starting state'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
if (-not $infra) { throw 'Run the Infra phase first.' }
$s = $Config.Settings
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup; $mi = $infra.sqlMiName

# SQL Managed Instance: no Contoso database left.
$deleted = @()
$sourceBack = $null
$instance = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $mi, '--subscription', $sub) -AllowFailure
if (-not $instance -or $instance.state -ne 'Ready') {
    Write-Attention "SQL MI $mi is $(if ($instance) { $instance.state } else { 'missing' }): its databases are not checked. Run Reset again once it is Ready."
}
else {
    # The databases of the migration scope; without a scope yet, every database the migration put on the instance.
    $scope = @(try { Get-MigrationScope } catch { @() })
    if (-not $scope) { $scope = @(Invoke-Az @('sql', 'midb', 'list', '-g', $rg, '--mi', $mi, '--subscription', $sub) -AllowFailure | Where-Object { $_ } | ForEach-Object { $_.name }) }
    foreach ($db in $scope) {
        # Clear any DMS databaseMigration tracking resource so the next offline DMS run starts fresh.
        Invoke-Az @('rest', '--method', 'delete', '--url', "https://management.azure.com$($instance.id)/providers/Microsoft.DataMigration/databaseMigrations/${db}?api-version=2025-06-30") -NoJson -AllowFailure | Out-Null
        $state = Invoke-Az @('sql', 'midb', 'show', '-g', $rg, '--mi', $mi, '-n', $db, '--subscription', $sub) -AllowFailure
        if (-not $state) { Write-Ok "$db not on $mi"; continue }
        if ($state.status -eq 'Restoring') {
            Invoke-Az @('sql', 'midb', 'log-replay', 'stop', '-g', $rg, '--mi', $mi, '-n', $db, '--subscription', $sub, '--yes') -NoJson -AllowFailure | Out-Null
        }
        else {
            Invoke-Az @('sql', 'midb', 'delete', '-g', $rg, '--mi', $mi, '-n', $db, '--subscription', $sub, '--yes') -NoJson | Out-Null
        }
        $deleted += $db
        Write-Done "$db deleted from $mi"
    }
}

# Customer server: end of the planned downtime.
$vm = Invoke-Az @('vm', 'get-instance-view', '-g', $rg, '-n', $s.vm.sourceName, '--subscription', $sub)
if (($vm.instanceView.statuses | Where-Object { $_.code -like 'PowerState/*' }).code -ne 'PowerState/running') {
    Write-Attention "VM $($s.vm.sourceName) is not running: run Start, then Reset again."
}
else {
    $out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-21-unfreeze' -TimeoutSeconds 600 -PassThru `
        -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\21-unfreeze.ps1')
    $lines = $out -split "`n"
    $lines | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('{') } | ForEach-Object { Write-Host "        $($_.TrimEnd())" }
    $sourceBack = ($lines | Where-Object { $_.Trim().StartsWith('{') } | Select-Object -Last 1) | ConvertFrom-Json
    if ("$(Get-Val $sourceBack 'website.status')" -eq 'ok') { Write-Ok "Old website answers again on $(Get-Val $sourceBack 'website.dbEngine')" }
    else { Write-Attention "Old website does not answer yet: $(Get-Val $sourceBack 'website.status')" }
}

# App Service: "coming soon" until the next cutover.
$result = Set-SiteOffline -Config $Config -Offline $true
if ($result -eq 'DONE') { Write-Done 'New website: coming soon page back' } else { Write-Ok 'New website: coming soon page' }

# Evidence of this run is kept in the repository, out of the way of the next run.
$artifacts = Get-ArtifactsDir
$runFiles = @(Get-ChildItem -LiteralPath $artifacts -File | Where-Object { $_.Name -match '^0[56]-' })
if ($runFiles.Count -gt 0) {
    $runDir = Join-Path $artifacts ("runs\" + (Get-Date).ToString('yyyy-MM-dd_HHmm'))
    New-Item -ItemType Directory -Force -Path $runDir | Out-Null
    $runFiles | Move-Item -Destination $runDir
    # The reset of a rehearsal is also the rehearsal of the rollback (docs/08-cutover-runbook.md).
    [ordered]@{
        rolledBackAt       = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
        how                = 'demo.ps1 -Phase Reset (the rollback of docs/08-cutover-runbook.md)'
        sqlMiDatabases     = [ordered]@{ deleted = $deleted }
        oldWebsite         = $(if ($sourceBack) { $sourceBack.website } else { $null })
        backgroundActivity = $(if ($sourceBack) { $sourceBack.activity } else { $null })
        newWebsite         = 'coming soon page'
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $runDir '07-rollback.json') -Encoding utf8
    Write-Done "Evidence of the run kept in artifacts/runs/$(Split-Path $runDir -Leaf)"
}
else { Write-Ok 'No run evidence to archive' }

# Start a fresh cockpit demo session: rewinds the dashboard to step 2 and clears "Ready to migrate?" and
# "Migration run" until each step runs live or is replayed via "Replay the rehearsal".
Save-State 'session' ([ordered]@{
        resetAt  = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
        replayed = [ordered]@{}
    })
Write-Done 'Demo session reset: cockpit back to step 2 (Prerequisites and Migration run cleared)'

Write-Attention 'Catalyst: cancel the current wave run, then start a new one. Never sign off the wave in a rehearsal: a completed wave is locked for good (docs/02-demo-flow.md).'
