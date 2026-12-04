#Requires -Version 7.2
# Phase Validation: evidence for step 6, the data check after the migration.
#   - In the demo, the validate-post-migration-data skill runs on the customer server (docs/02-demo-flow.md,
#     step 6) and saves its report to C:\ContosoOps\06-validation.md: this phase copies it into
#     artifacts/06-validation.md.
#   - Without a report from the skill newer than the restore, it runs the same RowCount profile as a script
#     (scripts/vm/source/60-validate-rowcount.ps1), labeled as a rehearsal result.
# Read-only on both databases. Idempotent: run it again to refresh the evidence.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Validation: data on SQL MI against SQL Server 2014'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
if (-not $infra) { throw 'Run the Infra phase first.' }
$s = $Config.Settings
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup; $mi = $infra.sqlMiName
$instance = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $mi, '--subscription', $sub)
# The databases come from the Catalyst wave (DMS) or from the Restore phase: their creation on SQL MI
# marks this migration, whichever tool did it.
$created = foreach ($db in (Get-MigrationScope)) {
    $state = Invoke-Az @('sql', 'midb', 'show', '-g', $rg, '--mi', $mi, '-n', $db, '--subscription', $sub) -AllowFailure
    if (-not $state -or $state.status -ne 'Online') { throw "$db is not online on ${mi}: migrate first (Catalyst wave, or the Restore phase)." }
    ([datetime]$state.creationDate).ToUniversalTime()
}
$migratedAt = ($created | Measure-Object -Maximum).Maximum
function Get-JsonLine([string]$Output) { ($Output -split "`n" | Where-Object { $_.Trim().StartsWith('{') } | Select-Object -Last 1) | ConvertFrom-Json }

# 1. Report of the skill, when it was run on the customer server after this migration.
$reportPath = 'C:\ContosoOps\06-validation.md'
$chunks = [Text.StringBuilder]::new(); $offset = 0; $first = $null
do {
    $out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-61-read-file' -PassThru -TimeoutSeconds 120 `
        -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\61-read-file.ps1') -Parameters @{ Path = $reportPath; Offset = "$offset" }
    $part = Get-JsonLine $out
    if (-not $first) { $first = $part }
    if (-not $part.present -or ([datetime]$part.lastWriteUtc).ToUniversalTime() -lt $migratedAt) { break }
    [void]$chunks.Append($part.chunk); $offset += $part.chunk.Length
} while ($part.chunk.Length -gt 0 -and $offset -lt $part.total)

$skillReport = $null
if ($first.present -and ([datetime]$first.lastWriteUtc).ToUniversalTime() -ge $migratedAt) {
    $compressed = [IO.MemoryStream]::new([Convert]::FromBase64String($chunks.ToString()))
    $gzip = [IO.Compression.GZipStream]::new($compressed, [IO.Compression.CompressionMode]::Decompress)
    $reader = [IO.StreamReader]::new($gzip, [Text.Encoding]::UTF8)
    $skillReport = $reader.ReadToEnd(); $reader.Dispose()
    # artifacts/ is committed: no user identity (the skill may name the Entra account it signed in with).
    $skillReport = $skillReport -replace '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+', '<user principal name>'
    Write-Ok "Report of the validate-post-migration-data skill found on the customer server ($($first.lastWriteUtc))"
}
elseif ($first.present) { Write-Skip "Report of the skill on the customer server is older than this migration ($($first.lastWriteUtc)): ignored" }
else { Write-Skip 'No report of the skill on the customer server: rehearsal check by script' }

# 2. RowCount check by script: rehearsal result, and a cross-check of the skill.
$sqlToken = (Invoke-Az @('account', 'get-access-token', '--resource', 'https://database.windows.net/', '--subscription', $sub)).accessToken
$out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-60-validate' -PassThru -TimeoutSeconds 600 `
    -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\60-validate-rowcount.ps1') `
    -Parameters @{ MiFqdn = $instance.fullyQualifiedDomainName } -ProtectedParameters @{ SqlToken = $sqlToken }
$check = Get-JsonLine $out
$backup = Read-Artifact '05-backup.json'
$finalBackups = @(if ($backup) { $backup.databases | ForEach-Object { [ordered]@{ database = $_.name; file = $_.file; lastLsn = $_.lastLsn; finishedAt = $_.backupFinishDate } } })
$check | Add-Member -NotePropertyName comparison -NotePropertyValue ([ordered]@{
        mode         = 'Quiesced: the source is frozen since the Freeze step'
        migratedAt   = $migratedAt.ToString('s') + 'Z'
        finalBackups = $finalBackups
    })
Save-Artifact '06-validation-script.json' $check
foreach ($db in $check.databases) {
    $rows = ($db.tables | Measure-Object -Property source -Sum).Sum
    $line = "{0}: {1} tables, {2:N0} rows on both sides" -f $db.database, $db.tablesSource, $rows
    if ($db.result -eq 'Passed') { Write-Ok $line } else { Write-Attention "$($db.database): $($db.result) $($db | ConvertTo-Json -Compress -Depth 5)" }
}

if ($env:DEMO_VALIDATE_COLLECT_ONLY -eq '1') {
    Write-Done "Snapshot collected in artifacts/06-validation-script.json ($($check.result)); handed to validate-post-migration-data"
    return
}
if ($skillReport) {
    Save-Artifact '06-validation.md' $skillReport
    Write-Done 'Skill report kept in artifacts/06-validation.md, script check in artifacts/06-validation-script.json'
}
else {
    $lines = @(
        '# Data validation (rehearsal check)'
        ''
        "In short: **$($check.result)**. Same user tables and same row counts on SQL Server 2014 and Azure SQL Managed Instance, checked on $(([datetime]$check.checkedAt).ToUniversalTime().ToString('yyyy-MM-dd HH:mm')) UTC."
        ''
        'This is the script check of a rehearsal, with the default `RowCount` profile of the `validate-post-migration-data` skill. In the demo, the skill itself runs on the customer server (docs/02-demo-flow.md, step 6), and its report replaces this file.'
        ''
        '| Database | Table | SQL Server 2014 | SQL MI | Result |'
        '|---|---|---:|---:|---|'
    )
    foreach ($db in $check.databases) {
        foreach ($t in $db.tables) { $lines += ('| {0} | {1} | {2:N0} | {3:N0} | {4} |' -f $db.database, $t.table, $t.source, $t.target, $(if ($t.match) { 'same' } else { 'DIFFERENT' })) }
        foreach ($t in $db.extraOnTarget) { $lines += "| $($db.database) | $t | absent | present | DIFFERENT |" }
    }
    $lines += ''
    $lines += "Comparison: quiesced, the source is frozen since the Freeze step.$(if ($finalBackups) { ' Final backups: ' + (($finalBackups | ForEach-Object { "$($_.database) LSN $($_.lastLsn)" }) -join ', ') + '.' })"
    Save-Artifact '06-validation.md' ($lines -join "`n")
    Write-Done "Rehearsal check kept in artifacts/06-validation.md: $($check.result)"
}
if ($check.result -ne 'Passed') { throw 'Data validation failed: see artifacts/06-validation.md.' }
