#Requires -Version 7.2
# Phase Backup: final full backups of both databases WITH CHECKSUM, verified, then sent to the private
# storage (one folder per database), ready for DMS or the Log Replay Service.
# The customer server uploads through the private endpoint, with a short-lived Microsoft Entra token of
# the presenter (no storage key, no SAS). Re-running takes fresh backups and replaces the previous ones.
# In the Catalyst wave, this is the "backup" manual step. Evidence: artifacts/05-backup.json.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Backup: final backups to the private storage'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
if (-not $infra) { throw 'Run the Infra phase first.' }
$s = $Config.Settings

$frozen = Read-Artifact '05-freeze.json'
if (-not $frozen) { Write-Attention 'The customer server is not frozen: the databases may still change after these backups (run Freeze first for the real cutover).' }

$token = (Invoke-Az @('account', 'get-access-token', '--resource', 'https://storage.azure.com/', '--subscription', $Config.SubscriptionId)).accessToken
$out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-20-backup' -PassThru -TimeoutSeconds 1800 `
    -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\20-backup-to-blob.ps1') `
    -Parameters @{ StorageAccount = $infra.storageAccountName; Databases = ((Get-MigrationScope) -join ',') } -ProtectedParameters @{ StorageToken = $token }
$evidence = ($out -split "`n" | Where-Object { $_.Trim().StartsWith('{') } | Select-Object -Last 1) | ConvertFrom-Json
Save-Artifact '05-backup.json' $evidence

foreach ($db in $evidence.databases) {
    Write-Done ("{0}: {1:N1} MB, checksum verified, {2} tables, {3:N0} rows, sent to {4}" -f $db.name, ($db.bytes / 1MB), $db.userTables, $db.userTableRows, $db.blob)
}
