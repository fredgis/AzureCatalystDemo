#Requires -Version 7.2
# Phase Infra: deploys the Azure resources in idempotent stages.
#   1. core  : networks, private storage (private endpoint + DNS), App Service, Bastion Developer
#   2. sqlmi : SQL Managed Instance free offer (long creation, started without waiting, never re-created)
#   3. vms   : the two private VMs
# Passwords come from the local DPAPI store (see Get-DemoSecret): the tenant governance makes Key Vaults private.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Infra: deploying the Azure resources'
Assert-AzLogin $Config | Out-Null
$sub = $Config.SubscriptionId
$rg = $Config.ResourceGroup
$s = $Config.Settings
$infraDir = Join-Path $Config.Root 'infra'

$operator = Invoke-Az @('ad', 'signed-in-user', 'show')
Write-Ok "Operator: $($operator.userPrincipalName)"

# Microsoft Entra app registration for the website sign-in (single tenant, ID token, no secret).
# Created once the website host name is known; the service principal lets tenant users sign in.
function Get-AuthClientId([string]$SiteHostName) {
    if (-not $SiteHostName) { return '' }
    $displayName = "Contoso Orders ($rg)"
    $callback = "https://$SiteHostName/.auth/login/aad/callback"
    $app = @(Invoke-Az @('ad', 'app', 'list', '--filter', "displayName eq '$displayName'")) | Where-Object { $_ } | Select-Object -First 1
    if (-not $app) {
        $app = Invoke-Az @('ad', 'app', 'create', '--display-name', $displayName, '--sign-in-audience', 'AzureADMyOrg',
            '--web-redirect-uris', $callback, '--enable-id-token-issuance', 'true')
        Write-Done "App registration for the website sign-in: $displayName"
    }
    elseif (@($app.web.redirectUris) -notcontains $callback) {
        Invoke-Az @('ad', 'app', 'update', '--id', $app.appId, '--web-redirect-uris', $callback, '--enable-id-token-issuance', 'true') -NoJson | Out-Null
        Write-Done "App registration $displayName updated (sign-in callback)"
    }
    else { Write-Ok "App registration for the website sign-in: $displayName" }
    if (-not (Invoke-Az @('ad', 'sp', 'show', '--id', $app.appId) -AllowFailure)) {
        Invoke-Az @('ad', 'sp', 'create', '--id', $app.appId) | Out-Null
    }
    return $app.appId
}

function Invoke-Deployment([string]$Name, [string]$Template, [hashtable]$Parameters, [switch]$NoWait) {
    $paramFile = Join-Path (Get-StateDir) "params-$Name.json"
    $payload = [ordered]@{
        '$schema'      = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'
        contentVersion = '1.0.0.0'
        parameters     = [ordered]@{}
    }
    foreach ($k in $Parameters.Keys) { $payload.parameters[$k] = @{ value = $Parameters[$k] } }
    try {
        $payload | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $paramFile -Encoding utf8
        $azArgs = @('deployment', 'group', 'create', '-g', $rg, '--subscription', $sub, '-n', $Name, '-f', $Template, '-p', "@$paramFile")
        if ($NoWait) { $azArgs += '--no-wait'; Invoke-Az $azArgs -NoJson | Out-Null; return $null }
        return (Invoke-Az $azArgs).properties.outputs
    }
    finally { Remove-Item -LiteralPath $paramFile -ErrorAction SilentlyContinue }
}

$tags = @{}; $s.tags.PSObject.Properties | ForEach-Object { $tags[$_.Name] = $_.Value }

# 1. Core
$net = @{}; $s.network.PSObject.Properties | ForEach-Object { $net[$_.Name] = $_.Value }
# Once SQL MI owns its subnet, the service manages the NSG and route table rules: never redeploy them.
$miSubnet = Invoke-Az @('network', 'vnet', 'subnet', 'show', '-g', $rg, '--vnet-name', $s.network.azureVnet, '-n', 'snet-sqlmi', '--subscription', $sub) -AllowFailure
$miNetworkLocked = [bool]($miSubnet -and $miSubnet.PSObject.Properties['serviceAssociationLinks'] -and @($miSubnet.serviceAssociationLinks).Count -gt 0)
if ($miNetworkLocked) { Write-Ok 'SQL MI subnet managed by the service: NSG and route table kept as they are' }
$previous = Read-State 'infra'
$authClientId = Get-AuthClientId $(if ($previous) { $previous.siteHostName } else { '' })
$coreParameters = @{
    miNetworkLocked  = $miNetworkLocked
    location         = $Config.Location
    namePrefix       = $s.namePrefix
    tags             = $tags
    network          = $net
    appServiceSku    = $s.appService.sku
    operatorObjectId = $operator.id
    authClientId     = $authClientId
}
$core = Invoke-Deployment -Name 'core' -Template (Join-Path $infraDir 'core.bicep') -Parameters $coreParameters
$state = [ordered]@{}
foreach ($p in $core.PSObject.Properties) { $state[$p.Name] = $p.Value.value }
if (-not $authClientId) {
    # First deployment: the host name is known now, so the sign-in can be configured.
    $coreParameters.authClientId = Get-AuthClientId $state.siteHostName
    $core = Invoke-Deployment -Name 'core' -Template (Join-Path $infraDir 'core.bicep') -Parameters $coreParameters
}
$state.authClientId = $coreParameters.authClientId
Save-State 'infra' $state
Write-Done "Networks, private storage $($state.storageAccountName), App Service $($state.siteName) (Microsoft Entra sign-in), Bastion Developer"

# 2. SQL Managed Instance (creation can take several hours; never re-created if it exists)
$mi = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $state.sqlMiName, '--subscription', $sub) -AllowFailure
if ($mi) {
    Write-Ok "SQL Managed Instance $($state.sqlMiName): $($mi.state) ($($mi.provisioningState))"
}
else {
    $running = Invoke-Az @('deployment', 'group', 'show', '-g', $rg, '-n', 'sqlmi', '--subscription', $sub) -AllowFailure
    if ($running -and $running.properties.provisioningState -in 'Running', 'Accepted') {
        Write-Ok "SQL Managed Instance $($state.sqlMiName): creation in progress"
    }
    else {
        Invoke-Deployment -Name 'sqlmi' -Template (Join-Path $infraDir 'sqlmi.bicep') -NoWait -Parameters @{
            location                 = $Config.Location
            tags                     = $tags
            name                     = $state.sqlMiName
            storageAccountName       = $state.storageAccountName
            miSubnetId               = $state.miSubnetId
            vCores                   = [int]$s.sqlmi.vCores
            storageGb                = [int]$s.sqlmi.storageGb
            freeOffer                = [bool]$s.sqlmi.freeOffer
            entraAdminLogin          = $operator.userPrincipalName
            entraAdminObjectId       = $operator.id
            scheduleTimeZoneId       = $s.vm.timeZone
        } | Out-Null
        Write-Done "SQL Managed Instance $($state.sqlMiName): creation started (not waiting)"
    }
}

# 3. VMs. The appliance VM is created once only: its installer turns off the Azure guest agent (ADR 0007).
$vm = @{}; $s.vm.PSObject.Properties | ForEach-Object { $vm[$_.Name] = $_.Value }
$applianceExists = [bool](Invoke-Az @('vm', 'show', '-g', $rg, '-n', $s.vm.applianceName, '--subscription', $sub) -AllowFailure)
if ($applianceExists) { Write-Ok "VM $($s.vm.applianceName) exists: created once, not redeployed" }
Invoke-Deployment -Name 'vms' -Template (Join-Path $infraDir 'vms.bicep') -Parameters @{
    location          = $Config.Location
    tags              = $tags
    serversSubnetId   = $state.serversSubnetId
    applianceSubnetId = $state.applianceSubnetId
    vmSettings        = $vm
    adminPassword     = (Get-DemoSecret 'vm-admin-password')
    deployAppliance   = -not $applianceExists
} | Out-Null
Write-Done "VMs $($s.vm.sourceName) ($($s.vm.sourceSize)) and $($s.vm.applianceName) ($($s.vm.applianceSize))"
