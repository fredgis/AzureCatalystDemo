#Requires -Version 7.2
# Phase Restore, for rehearsals only: restores the final backups on SQL Managed Instance with the Log Replay
# Service (LRS), which shares its technology with DMS. The instance reads the private storage through its
# private endpoint, with its own managed identity (no SAS, no key). Autocomplete mode: each database comes
# online once its last backup is restored.
# It is not the method of the demo: recommend-migration-path selects Azure DMS offline, run by the Catalyst
# wave, and rules LRS out, since its documentation requires the FULL recovery model and both databases run in
# SIMPLE. So it runs only with DEMO_REHEARSAL_GO=1, and its evidence says it was LRS.
# Idempotent: a database already online is left as it is, a restore in progress is only followed.
# Evidence: artifacts/05-restore.json.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Restore: backups to SQL Managed Instance (Log Replay Service, managed identity)'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
if (-not $infra) { throw 'Run the Infra phase first.' }
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup; $mi = $infra.sqlMiName

$instance = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $mi, '--subscription', $sub)
if ($instance.state -ne 'Ready') { throw "SQL MI $mi is $($instance.state). Wait for it, or run the Start phase." }
$go = Get-GoDecision
# The method of the skill, not ours: LRS runs only when the skill allows it, or for a rehearsal that says so.
$lrs = @(Get-Val (Read-Artifact '03-recommendation.json') 'methodCandidates' | Where-Object { $_ -and $_.method -eq 'Log Replay Service' }) | Select-Object -First 1
if ($lrs -and $lrs.status -eq 'unavailable') {
    if ($env:DEMO_REHEARSAL_GO -ne '1') {
        throw "Step 3 rules the Log Replay Service out: $($lrs.reason) The demo migrates with $($go.method), run by the Catalyst wave. For a rehearsal only: DEMO_REHEARSAL_GO=1."
    }
    Write-Attention "Rehearsal: Log Replay Service, which step 3 rules out ($($go.method) is the method of the demo)"
}
else { Write-Ok "Go from step 3: $($go.method)" }
$backup = Read-Artifact '05-backup.json'
if (-not $backup) { throw 'No backup evidence (artifacts/05-backup.json): run the Backup phase first.' }

function Get-ManagedDb([string]$Name) {
    Invoke-Az @('sql', 'midb', 'show', '-g', $rg, '--mi', $mi, '-n', $Name, '--subscription', $sub) -AllowFailure
}

# `az sql midb log-replay start` insists on --storage-sas even with a managed identity, so the restore
# is started through ARM directly: a managed database created in RestoreExternalBackup mode.
$body = Join-Path (Get-StateDir) 'lrs-body.json'
$started = @{}
try {
    foreach ($db in $backup.databases) {
        $existing = Get-ManagedDb $db.name
        if ($existing -and $existing.status -eq 'Online') { Write-Ok "$($db.name) already online on $mi"; continue }
        if ($existing) { Write-Ok "$($db.name): restore in progress ($($existing.status))"; continue }
        $folder = ($db.blob -replace '/[^/]+$', '')
        [ordered]@{
            location   = $instance.location
            properties = [ordered]@{
                createMode               = 'RestoreExternalBackup'
                storageContainerUri      = "https://$($infra.storageAccountName).blob.core.windows.net/$folder"
                storageContainerIdentity = 'ManagedIdentity'
                autoCompleteRestore      = $true
                lastBackupName           = $db.file
            }
        } | ConvertTo-Json | Set-Content -LiteralPath $body -Encoding utf8
        $url = "https://management.azure.com/subscriptions/$sub/resourceGroups/$rg/providers/Microsoft.Sql/managedInstances/$mi/databases/$($db.name)?api-version=2023-08-01"
        Invoke-Az @('rest', '--method', 'put', '--url', $url, '--body', "@$body", '--headers', 'Content-Type=application/json') -NoJson | Out-Null
        $started[$db.name] = (Get-Date).ToUniversalTime()
        Write-Done "$($db.name): restore started from $($db.file)"
    }
}
finally { Remove-Item -LiteralPath $body -ErrorAction SilentlyContinue }

# Follow until every database is online (a small database takes a few minutes).
$deadline = (Get-Date).AddMinutes(60)
$results = @()
foreach ($db in $backup.databases) {
    do {
        $state = Get-ManagedDb $db.name
        $status = if ($state) { $state.status } else { 'NotFound' }
        if ($status -eq 'Online') { break }
        if ($status -in 'Inaccessible', 'Offline', 'Suspect') { throw "$($db.name) is $status on $mi. Details: az sql midb log-replay show -g $rg --mi $mi -n $($db.name)" }
        if (-not $state -and -not $started.ContainsKey($db.name)) { throw "$($db.name) not found on $mi." }
        $lrs = Invoke-Az @('sql', 'midb', 'log-replay', 'show', '-g', $rg, '--mi', $mi, '-n', $db.name, '--subscription', $sub) -AllowFailure
        $detail = if ($lrs) { "LRS $($lrs.status), $($lrs.percentCompleted)%$(if ($lrs.blockReason) { ", blocked: $($lrs.blockReason)" })" } else { '' }
        Write-Host "        $(Get-Date -Format 'HH:mm:ss') $($db.name): $status $detail"
        Start-Sleep -Seconds 30
    } until ((Get-Date) -gt $deadline)
    if ($status -ne 'Online') { throw "$($db.name) not online after 60 minutes." }
    $results += [ordered]@{
        name          = $db.name
        backupFile    = $db.file
        status        = $status
        onlineAt      = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
        restoreMethod = 'Log Replay Service, autocomplete, managed identity'
        collation     = $state.collation
    }
    Write-Ok "$($db.name) online on $mi"
}

Save-Artifact '05-restore.json' ([ordered]@{ instance = $mi; restoredAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'; method = 'Log Replay Service (rehearsal; the method of step 3 is the one of the Catalyst wave)'; recommendedMethod = $go.method; databases = $results })
