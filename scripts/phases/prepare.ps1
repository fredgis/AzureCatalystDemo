#Requires -Version 7.2
# Phase Prepare: closes the technical prerequisites of the migration before the wave, and keeps the
# evidence the generate-migration-prerequisite-plan skill asks for (artifacts/03-evidence/).
#   1. Directory Readers for the SQL MI identity (Microsoft Entra logins).
#   2. Microsoft Entra login for the website managed identity (database users come after the restore).
#   3. Connectivity from the customer network: DNS, TCP 1433, Entra connection, SQL MI reading a backup
#      in the private storage with its managed identity.
#   4. Connectivity from App Service to SQL MI (network integration), through the Kudu console.
#   5. Inventory: instance, provider registration, role assignments, backups, source baseline.
# Idempotent: run it again after each change, the evidence is refreshed.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Prepare: target prerequisites and their evidence'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
if (-not $infra) { throw 'Run the Infra phase first.' }
$s = $Config.Settings
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup; $mi = $infra.sqlMiName
$evidenceDir = Join-Path (Get-ArtifactsDir) '03-evidence'
New-Item -ItemType Directory -Force -Path $evidenceDir | Out-Null
function Save-Evidence([string]$Name, $Object) {
    $now = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
    if ($Object -is [System.Collections.IDictionary]) { if (-not $Object.Contains('collectedAt')) { $Object['collectedAt'] = $now } }
    elseif (-not $Object.PSObject.Properties['collectedAt']) { $Object | Add-Member -NotePropertyName collectedAt -NotePropertyValue $now }
    $Object | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $evidenceDir $Name) -Encoding utf8
}
function Get-JsonLine([string]$Output) { ($Output -split "`n" | Where-Object { $_.Trim().StartsWith('{') } | Select-Object -Last 1) | ConvertFrom-Json }

$instance = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $mi, '--subscription', $sub)
if ($instance.state -ne 'Ready') { throw "SQL MI $mi is $($instance.state): run Prepare again once it is Ready." }
Save-Evidence 'p23-001-instance.json' ([ordered]@{
        provisioningState = $instance.provisioningState; state = $instance.state; sku = $instance.sku.name; tier = $instance.sku.tier
        vCores = $instance.vCores; storageGb = $instance.storageSizeInGb; pricingModel = $instance.pricingModel
        publicDataEndpointEnabled = $instance.publicDataEndpointEnabled; subnet = ($instance.subnetId -split '/')[-1]
        entraOnly = $instance.administrators.azureAdOnlyAuthentication; region = $instance.location
    })
Write-Ok "SQL MI $mi Ready ($($instance.sku.name), $($instance.vCores) vCores)"

# 1. Directory Readers.
if ((Grant-DirectoryReaders $instance.identity.principalId) -eq 'DONE') { Write-Done 'Directory Readers granted to the instance identity' }
else { Write-Ok 'Directory Readers: instance identity already a member' }

# 2. Entra login for the website identity (retried while the directory role applies).
$login = $null
for ($attempt = 1; $attempt -le 10 -and -not $login; $attempt++) {
    $sqlToken = (Invoke-Az @('account', 'get-access-token', '--resource', 'https://database.windows.net/', '--subscription', $sub)).accessToken
    try {
        $out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-30-mi-access' -PassThru -TimeoutSeconds 300 `
            -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\30-mi-access.ps1') `
            -Parameters @{ MiFqdn = $instance.fullyQualifiedDomainName; Principal = $infra.siteName; LoginOnly = 'true' } -ProtectedParameters @{ SqlToken = $sqlToken }
        $login = Get-JsonLine $out
    }
    catch {
        if ($attempt -eq 10) { throw }
        Write-Host "        $(Get-Date -Format 'HH:mm:ss') not ready yet, retrying in 60 s: $($_.Exception.Message.Split([Environment]::NewLine)[0])"
        Start-Sleep -Seconds 60
    }
}
if (@($login.created).Count -gt 0) { Write-Done "Entra login for the website identity $($login.principal)" } else { Write-Ok "Entra login for the website identity $($login.principal)" }
Save-Evidence 'com-004-website-login.json' ([ordered]@{
        principal     = 'App Service system-assigned managed identity of the new website'
        login         = 'Microsoft Entra login (FROM EXTERNAL PROVIDER) on the instance'
        engineEdition = $login.engineEdition
        databaseUsers = 'created at the cutover, once the databases are on the instance'
    })

# 3. Connectivity from the customer network, with the latest backup as the test file.
$backup = Read-Artifact '05-backup.json'
if (-not $backup) {
    $last = Get-ChildItem -LiteralPath (Join-Path (Get-ArtifactsDir) 'runs') -Recurse -Filter '05-backup.json' -ErrorAction SilentlyContinue | Sort-Object FullName | Select-Object -Last 1
    if ($last) { $backup = Get-Content -Raw -LiteralPath $last.FullName | ConvertFrom-Json }
}
$backupDbs = @(Get-Val $backup 'databases' | Where-Object { $_ -and (Get-Val $_ 'blob') })
if ($backupDbs.Count -eq 0) { throw 'No backup blob recorded in 05-backup.json yet: run the Backup phase once (outside the freeze, it is only a test file).' }
$sqlToken = (Invoke-Az @('account', 'get-access-token', '--resource', 'https://database.windows.net/', '--subscription', $sub)).accessToken
$out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-35-connectivity' -PassThru -TimeoutSeconds 600 `
    -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\35-connectivity-tests.ps1') `
    -Parameters @{ MiFqdn = $instance.fullyQualifiedDomainName; StorageAccount = $infra.storageAccountName; BackupBlob = "$(Get-Val $backupDbs[0] 'blob')" } `
    -ProtectedParameters @{ SqlToken = $sqlToken }
$network = Get-JsonLine $out
Save-Evidence 'com-005-connectivity-onprem.json' $network
$miRead = [bool](Get-Val $network 'miReadsBackup.ok')
if ((Get-Val $network 'tcp1433') -and (Get-Val $network 'entraConnection.ok') -and $miRead) { Write-Ok "Customer network: DNS $($network.dns.sqlMi) / storage $($network.dns.storage), TCP 1433, Entra connection, SQL MI reads the backup" }
else { Write-Attention "Customer network checks: $($network | ConvertTo-Json -Compress -Depth 5)" }

# 4. App Service to SQL MI, through the network integration (Kudu console, Entra token).
$site = Invoke-Az @('webapp', 'show', '-g', $rg, '-n', $infra.siteName, '--subscription', $sub)
$scm = ($site.hostNameSslStates | Where-Object { $_.hostType -eq 'Repository' } | Select-Object -First 1).name
$token = (Invoke-Az @('account', 'get-access-token', '--resource', 'https://management.azure.com/', '--subscription', $sub)).accessToken
$command = @{ command = "tcpping $($instance.fullyQualifiedDomainName):1433"; dir = 'site' } | ConvertTo-Json
$ping = Invoke-RestMethod -Uri "https://$scm/api/command" -Method Post -Headers @{ Authorization = "Bearer $token" } -Body $command -ContentType 'application/json' -TimeoutSec 120
$appOk = "$($ping.Output)" -match 'Connected to'
Save-Evidence 'com-005-connectivity-appservice.json' ([ordered]@{ testedAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'; from = 'App Service (network integration)'; command = 'tcpping <instance>:1433'; connected = $appOk; output = "$($ping.Output)".Trim() })
if ($appOk) { Write-Ok 'App Service reaches SQL MI on 1433' } else { Write-Attention "App Service to SQL MI: $($ping.Output) $($ping.Error)" }

# 5. Inventory evidence.
$provider = (Invoke-Az @('provider', 'show', '-n', 'Microsoft.DataMigration', '--subscription', $sub)).registrationState
$storageId = (Invoke-Az @('storage', 'account', 'show', '-g', $rg, '-n', $infra.storageAccountName, '--subscription', $sub)).id
$roles = @(Invoke-Az @('role', 'assignment', 'list', '--scope', $storageId, '--subscription', $sub) | ForEach-Object {
        [ordered]@{ role = $_.roleDefinitionName; principalType = $_.principalType; isSqlMiIdentity = ($_.principalId -eq $instance.identity.principalId) }
    })
Save-Evidence 'p23-006-provider.json' ([ordered]@{ provider = 'Microsoft.DataMigration'; registrationState = $provider })
Save-Evidence 'com-004-roles.json' ([ordered]@{
        directoryReaders = 'SQL MI identity is a member'
        storageRoleAssignments = $roles
        sqlMiEntraAdmin = 'set (user principal, not exported)'
        websiteLogin = "Microsoft Entra login for the website managed identity on SQL MI"
    })
Write-Ok "Microsoft.DataMigration $provider; $($roles.Count) role assignment(s) on the storage"

# Register, evidence records and skill request, built from the files above.
& (Join-Path $PSScriptRoot 'evidence.ps1') -Config $Config
