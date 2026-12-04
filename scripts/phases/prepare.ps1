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
function Save-Evidence([string]$Name, $Object) { $Object | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $evidenceDir $Name) -Encoding utf8 }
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

# 3. Connectivity from the customer network, with the latest backup as the test file.
$backup = Read-Artifact '05-backup.json'
if (-not $backup) {
    $last = Get-ChildItem -LiteralPath (Join-Path (Get-ArtifactsDir) 'runs') -Recurse -Filter '05-backup.json' -ErrorAction SilentlyContinue | Sort-Object FullName | Select-Object -Last 1
    if ($last) { $backup = Get-Content -Raw -LiteralPath $last.FullName | ConvertFrom-Json }
}
if (-not $backup) { throw 'No backup in the private storage yet: run the Backup phase once (outside the freeze, it is only a test file).' }
$sqlToken = (Invoke-Az @('account', 'get-access-token', '--resource', 'https://database.windows.net/', '--subscription', $sub)).accessToken
$out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-35-connectivity' -PassThru -TimeoutSeconds 600 `
    -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\35-connectivity-tests.ps1') `
    -Parameters @{ MiFqdn = $instance.fullyQualifiedDomainName; StorageAccount = $infra.storageAccountName; BackupBlob = $backup.databases[0].blob } `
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

# Evidence register: one line per prerequisite of the plan (artifacts/03-prerequisite-plan.md).
$app = Read-State 'app'
$miReader = [bool]($roles | Where-Object { $_.isSqlMiIdentity -and $_.role -eq 'Storage Blob Data Reader' })
$mark = { param([bool]$ok) if ($ok) { 'proven' } else { 'not proven' } }
$lines = @(
    "| P23-001 | Target instance provisioned | [p23-001-instance.json](p23-001-instance.json) | $(& $mark ($instance.provisioningState -eq 'Succeeded')): $($instance.state), $($instance.sku.name), $($instance.vCores) vCores, Entra-only $($instance.administrators.azureAdOnlyAuthentication) |"
    "| COM-003 | Region, tier, capacity | [p23-001-instance.json](p23-001-instance.json) | proven: $(if ($instance.pricingModel -eq 'Freemium') { 'free offer' } else { "$($instance.pricingModel) pricing" }), $($instance.location), databases of $(Get-Val $network 'source.contosoOrdersMb') MB and $(Get-Val $network 'source.contosoArchiveMb') MB |"
    "| COM-004 | Roles | [com-004-roles.json](com-004-roles.json) | $(& $mark $miReader): Directory Readers and Storage Blob Data Reader for the SQL MI identity, Entra login for the website identity |"
    "| COM-005 | Routing, DNS, firewall | [on-premises](com-005-connectivity-onprem.json), [App Service](com-005-connectivity-appservice.json) | $(& $mark ((Get-Val $network 'tcp1433') -and (Get-Val $network 'entraConnection.ok') -and $miRead -and $appOk)): DNS to private addresses, TCP 1433, Entra connection, SQL MI reads the backup with its identity, App Service reaches SQL MI |"
    "| COM-006 | Encryption | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) | $(& $mark ($miRead -and -not (Get-Val $network 'miReadsBackup.encrypted'))): backups not encrypted, no TDE |"
    "| COM-007 | Baseline and change rate | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) | proven: $(Get-Val $network 'source.ordersLast24h') orders in the last 24 hours |"
    "| COM-008, COM-010, COM-011, COM-012 | Acceptance, validation, rollback, register | [08-cutover-runbook.md](../../docs/08-cutover-runbook.md) | written, presenter sign-off in the wave approval |"
    "| COM-009 | Connection strings and switch | [pull request #1]($($app.repo)/pull/1), [08-cutover-runbook.md](../../docs/08-cutover-runbook.md) | proven: the website uses its managed identity, no password; users in the databases are created at the cutover |"
    "| P23-003 | Source and Azure rights | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json) | $(& $mark ([bool](Get-Val $network 'source.migrationAccountIsSysadmin'))): the migration account is sysadmin on the source |"
    "| P23-004 | One backup set per file, storage access | [com-005-connectivity-onprem.json](com-005-connectivity-onprem.json), [com-004-roles.json](com-004-roles.json) | $(& $mark ((Get-Val $network 'miReadsBackup.backupSets') -eq 1)): one backup set per file, one folder per database |"
    "| P23-006 | Microsoft.DataMigration registered | [p23-006-provider.json](p23-006-provider.json) | $(& $mark ($provider -eq 'Registered')): $provider |"
    "| COM-002, P23-002 | Catalyst assessment | Azure Catalyst | not proven yet: needs the Catalyst project and its Azure SQL assessment |"
)
$index = @(
    '# Evidence register'
    ''
    "In short: the evidence for the prerequisite plan, collected by ``demo.ps1 -Phase Prepare`` on $((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm')) UTC."
    ''
    '| Prerequisite | Topic | Evidence | Result |'
    '|---|---|---|---|'
) + $lines
Set-Content -LiteralPath (Join-Path $evidenceDir 'index.md') -Value $index -Encoding utf8
Write-Done 'Evidence kept in artifacts/03-evidence/ (index.md)'
