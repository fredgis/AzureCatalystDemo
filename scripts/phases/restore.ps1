#Requires -Version 7.2
# Phase Restore: restores the final backups on SQL Managed Instance with Azure Database Migration Service
# (Azure DMS offline), the exact method selected in step 3. The target SQL Managed Instance reads the
# private, keyless storage account through its private endpoint with its system-assigned managed identity
# (authType=ManagedIdentity, no SAS, no storage key, no Self-Hosted Integration Runtime).
# Idempotent: a database already online is left as it is; a DMS migration in progress is followed until Online.
# Evidence: artifacts/05-restore.json.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Restore: backups to SQL Managed Instance (Azure DMS offline, managed identity)'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
if (-not $infra) { throw 'Run the Infra phase first.' }
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup; $mi = $infra.sqlMiName
$dmsApi = '2025-06-30'

$instance = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $mi, '--subscription', $sub)
if ($instance.state -ne 'Ready') { throw "SQL MI $mi is $($instance.state). Wait for it, or run the Start phase." }
$go = Get-GoDecision
Write-Ok "Go from step 3: $($go.method) ($($go.go))"
$backup = Read-Artifact '05-backup.json'
if (-not $backup) { throw 'No backup evidence (artifacts/05-backup.json): run the Backup phase first.' }

# Reuse the Azure DMS (SqlMigrationServices) resource in the resource group, or create ContosoDMSDemo if absent.
$dmsServices = @(Invoke-Az @('resource', 'list', '-g', $rg, '--subscription', $sub, '--resource-type', 'Microsoft.DataMigration/SqlMigrationServices') -AllowFailure | Where-Object { $_ })
if ($dmsServices.Count -gt 0) {
    $dmsId = $dmsServices[0].id
    $dmsName = $dmsServices[0].name
    Write-Ok "Azure DMS service: $dmsName"
}
else {
    $configuredDms = "$(Get-Val $Config.Settings 'catalyst.dmsServiceName')"
    $dmsName = $(if ($configuredDms) { $configuredDms } else { 'ContosoDMSDemo' })
    $dmsId = "/subscriptions/$sub/resourceGroups/$rg/providers/Microsoft.DataMigration/SqlMigrationServices/$dmsName"
    $dmsBody = Join-Path (Get-StateDir) 'dms-service-body.json'
    try {
        [ordered]@{ location = $instance.location } | ConvertTo-Json | Set-Content -LiteralPath $dmsBody -Encoding utf8
        Invoke-Az @('rest', '--method', 'put', '--url', "https://management.azure.com$dmsId?api-version=$dmsApi", '--body', "@$dmsBody", '--headers', 'Content-Type=application/json') -NoJson | Out-Null
    }
    finally { Remove-Item -LiteralPath $dmsBody -ErrorAction SilentlyContinue }
    Write-Done "Azure DMS service created: $dmsName"
}

$miId = $instance.id
$stId = "/subscriptions/$sub/resourceGroups/$rg/providers/Microsoft.Storage/storageAccounts/$($infra.storageAccountName)"

function Get-ManagedDb([string]$Name) {
    Invoke-Az @('sql', 'midb', 'show', '-g', $rg, '--mi', $mi, '-n', $Name, '--subscription', $sub) -AllowFailure
}
function Get-DmsMigration([string]$Name) {
    Invoke-Az @('rest', '--method', 'get', '--url', "https://management.azure.com$miId/providers/Microsoft.DataMigration/databaseMigrations/${Name}?api-version=$dmsApi") -AllowFailure
}

$body = Join-Path (Get-StateDir) 'dms-body.json'
$started = @{}
try {
    foreach ($db in $backup.databases) {
        $existing = Get-ManagedDb $db.name
        if ($existing -and $existing.status -eq 'Online') { Write-Ok "$($db.name) already online on $mi"; continue }
        $mig = Get-DmsMigration $db.name
        $migStatus = "$(Get-Val $mig 'properties.migrationStatus')"
        if ($existing -or ($mig -and $migStatus -in 'InProgress', 'Restoring', 'Completing')) {
            Write-Ok "$($db.name): DMS offline migration in progress ($migStatus)"
            continue
        }
        $folder = ($db.blob -replace '/[^/]+$', '')
        [ordered]@{
            properties = [ordered]@{
                kind                 = 'SqlMi'
                sourceDatabaseName   = $db.name
                scope                = $miId
                migrationService     = $dmsId
                offlineConfiguration = [ordered]@{
                    offline        = $true
                    lastBackupName = $db.file
                }
                backupConfiguration  = [ordered]@{
                    sourceLocation = [ordered]@{
                        fileStorageType = 'AzureBlob'
                        azureBlob       = [ordered]@{
                            authType                 = 'ManagedIdentity'
                            identity                 = [ordered]@{ type = 'SystemAssigned' }
                            blobContainerName        = $folder
                            storageAccountResourceId = $stId
                        }
                    }
                }
            }
        } | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $body -Encoding utf8
        $url = "https://management.azure.com$miId/providers/Microsoft.DataMigration/databaseMigrations/$($db.name)?api-version=$dmsApi"
        Invoke-Az @('rest', '--method', 'put', '--url', $url, '--body', "@$body", '--headers', 'Content-Type=application/json') -NoJson | Out-Null
        $started[$db.name] = (Get-Date).ToUniversalTime()
        Write-Done "$($db.name): Azure DMS offline migration started in $dmsName from $folder/$($db.file)"
    }
}
finally { Remove-Item -LiteralPath $body -ErrorAction SilentlyContinue }

# Follow until every database is online on SQL Managed Instance.
$deadline = (Get-Date).AddMinutes(60)
$results = @()
foreach ($db in $backup.databases) {
    do {
        $state = Get-ManagedDb $db.name
        $status = if ($state) { $state.status } else { 'NotFound' }
        if ($status -eq 'Online') { break }
        $mig = Get-DmsMigration $db.name
        $migStatus = "$(Get-Val $mig 'properties.migrationStatus')"
        $migErr = "$(Get-Val $mig 'properties.migrationFailureError.message')"
        if ($migStatus -in 'Failed', 'Canceled') { throw "$($db.name) DMS migration $($migStatus): $migErr" }
        if ($status -in 'Inaccessible', 'Offline', 'Suspect') { throw "$($db.name) is $status on $mi." }
        if (-not $state -and -not $mig -and -not $started.ContainsKey($db.name)) { throw "$($db.name) not found on $mi or in $dmsName." }
        Write-Host "        $(Get-Date -Format 'HH:mm:ss') $($db.name): db=$status dms=$migStatus"
        Start-Sleep -Seconds 20
    } until ((Get-Date) -gt $deadline)
    if ($status -ne 'Online') { throw "$($db.name) not online after 60 minutes." }
    $results += [ordered]@{
        name          = $db.name
        backupFile    = $db.file
        status        = $status
        onlineAt      = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
        restoreMethod = "Azure DMS (offline) via $dmsName, managed identity"
        collation     = $state.collation
    }
    Write-Ok "$($db.name) online on $mi"
}

Save-Artifact '05-restore.json' ([ordered]@{ instance = $mi; dmsService = $dmsName; restoredAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'; method = 'Azure DMS (offline), managed identity'; recommendedMethod = $go.method; databases = $results })
