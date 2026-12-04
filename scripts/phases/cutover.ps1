#Requires -Version 7.2
# Phase Cutover: switches the website to SQL Managed Instance, once the databases are online there.
#   1. Directory Readers role for the instance identity, so the instance can create Microsoft Entra logins.
#   2. Login and users for the website managed identity, with the rights of the original SQL login.
#   3. App Service connection string to the instance, with managed identity authentication (no password).
#   4. The "coming soon" page is removed, and the website status must report Azure SQL Managed Instance.
# Idempotent. In the Catalyst wave, this is the "switch-over" step. Evidence: artifacts/05-cutover.json.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Cutover: the website moves to SQL Managed Instance'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
if (-not $infra) { throw 'Run the Infra phase first.' }
$s = $Config.Settings
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup; $mi = $infra.sqlMiName

$instance = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $mi, '--subscription', $sub)
if ($instance.state -ne 'Ready') { throw "SQL MI $mi is $($instance.state)." }
foreach ($db in 'ContosoOrders', 'ContosoArchive') {
    $state = Invoke-Az @('sql', 'midb', 'show', '-g', $rg, '--mi', $mi, '-n', $db, '--subscription', $sub) -AllowFailure
    if (-not $state -or $state.status -ne 'Online') { throw "$db is not online on ${mi}: run the Catalyst wave migration step (or the Restore phase) first." }
}
Write-Ok "Both databases online on $mi"

# 1. Directory Readers for the instance identity (Microsoft Graph, as a tenant administrator).
$directoryReaders = '88d8e3e3-8f55-4a1e-953a-9b9898b8876b'
$miPrincipal = $instance.identity.principalId
$roleUrl = "https://graph.microsoft.com/v1.0/directoryRoles(roleTemplateId='$directoryReaders')"
$members = Invoke-Az @('rest', '--method', 'get', '--url', "$roleUrl/members?`$select=id") -AllowFailure
if (-not $members) {
    $body = Join-Path (Get-StateDir) 'graph-body.json'
    @{ roleTemplateId = $directoryReaders } | ConvertTo-Json | Set-Content -LiteralPath $body -Encoding utf8
    try { Invoke-Az @('rest', '--method', 'post', '--url', 'https://graph.microsoft.com/v1.0/directoryRoles', '--body', "@$body", '--headers', 'Content-Type=application/json') | Out-Null }
    finally { Remove-Item -LiteralPath $body -ErrorAction SilentlyContinue }
    $members = Invoke-Az @('rest', '--method', 'get', '--url', "$roleUrl/members?`$select=id")
}
if (@($members.value.id) -contains $miPrincipal) { Write-Ok "Directory Readers: instance identity already a member" }
else {
    $body = Join-Path (Get-StateDir) 'graph-body.json'
    @{ '@odata.id' = "https://graph.microsoft.com/v1.0/directoryObjects/$miPrincipal" } | ConvertTo-Json | Set-Content -LiteralPath $body -Encoding utf8
    try { Invoke-Az @('rest', '--method', 'post', '--url', "$roleUrl/members/`$ref", '--body', "@$body", '--headers', 'Content-Type=application/json') -NoJson | Out-Null }
    finally { Remove-Item -LiteralPath $body -ErrorAction SilentlyContinue }
    Write-Done 'Directory Readers granted to the instance identity'
}

# 2. Login and users for the website identity, created on the instance through the customer network.
$access = $null
for ($attempt = 1; $attempt -le 10 -and -not $access; $attempt++) {
    $sqlToken = (Invoke-Az @('account', 'get-access-token', '--resource', 'https://database.windows.net/', '--subscription', $sub)).accessToken
    try {
        $out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-30-mi-access' -PassThru -TimeoutSeconds 300 `
            -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\30-mi-access.ps1') `
            -Parameters @{ MiFqdn = $instance.fullyQualifiedDomainName; Principal = $infra.siteName } -ProtectedParameters @{ SqlToken = $sqlToken }
        $access = ($out -split "`n" | Where-Object { $_.Trim().StartsWith('{') } | Select-Object -Last 1) | ConvertFrom-Json
    }
    catch {
        # A new Directory Readers membership takes a few minutes to apply.
        if ($attempt -eq 10) { throw }
        Write-Host "        $(Get-Date -Format 'HH:mm:ss') not ready yet, retrying in 60 s: $($_.Exception.Message.Split([Environment]::NewLine)[0])"
        Start-Sleep -Seconds 60
    }
}
if (@($access.created).Count -gt 0) { Write-Done "Website identity $($access.principal): $(@($access.created) -join ', ')" }
else { Write-Ok "Website identity $($access.principal): login and users already in place" }

# 3. Connection string, with managed identity authentication: no password anywhere.
$csName = $s.appService.connectionStringName
$csValue = "Server=tcp:$($instance.fullyQualifiedDomainName),1433;Database=ContosoOrders;Authentication=$($s.appService.sqlAuthentication);Encrypt=True;Connect Timeout=30"
$siteId = (Invoke-Az @('webapp', 'show', '-g', $rg, '-n', $infra.siteName, '--subscription', $sub)).id
$current = Invoke-Az @('rest', '--method', 'post', '--url', "https://management.azure.com$siteId/config/connectionstrings/list?api-version=2024-04-01")
$existing = $current.properties.PSObject.Properties[$csName]
if ($existing -and $existing.Value.value -eq $csValue) { Write-Ok "Connection string $csName already points to $mi" }
else {
    $strings = [ordered]@{}
    foreach ($p in $current.properties.PSObject.Properties) { $strings[$p.Name] = @{ value = $p.Value.value; type = $p.Value.type } }
    $strings[$csName] = @{ value = $csValue; type = 'SQLAzure' }
    $body = Join-Path (Get-StateDir) 'connectionstrings.json'
    @{ properties = $strings } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $body -Encoding utf8
    try { Invoke-Az @('rest', '--method', 'put', '--url', "https://management.azure.com$siteId/config/connectionstrings?api-version=2024-04-01", '--body', "@$body") | Out-Null }
    finally { Remove-Item -LiteralPath $body -ErrorAction SilentlyContinue }
    Write-Done "Connection string $csName points to $mi (managed identity)"
}

# 4. Website back online, only once the modernized code is deployed.
$health = $null
$deployed = Test-SiteFile -Config $Config -Path 'Web.config'
if (-not $deployed) {
    Write-Attention 'The modernized website is not deployed yet (Modernize CLI step): the "coming soon" page stays.'
}
else {
    $result = Set-SiteOffline -Config $Config -Offline $false
    if ($result -eq 'DONE') { Write-Done 'Coming soon page removed' }
    $deadline = (Get-Date).AddMinutes(5)
    do {
        try { $health = Invoke-RestMethod -Uri "https://$($infra.siteHostName)/Home/Health" -TimeoutSec 60 } catch { Start-Sleep -Seconds 15 }
    } until (($health -and $health.isAzure) -or (Get-Date) -gt $deadline)
    if (-not ($health -and $health.isAzure)) { throw 'The website does not report Azure SQL Managed Instance. Check its logs in the portal.' }
    Write-Ok "Website: $($health.webHost) -> $($health.dbEngine) ($($health.dbServer))"
}

Save-Artifact '05-cutover.json' ([ordered]@{
        cutoverAt      = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
        instance       = $mi
        websiteAccess  = [ordered]@{ principal = $access.principal; rights = $access.rights; authentication = $s.appService.sqlAuthentication }
        websiteHealth  = $health
        websiteOnline  = [bool]($health -and $health.isAzure)
    })
