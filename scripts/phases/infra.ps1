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
$operatorIp = (Invoke-RestMethod -Uri 'https://api.ipify.org' -TimeoutSec 15).Trim()
Write-Ok "Operator: $($operator.userPrincipalName), public IP $operatorIp"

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
$core = Invoke-Deployment -Name 'core' -Template (Join-Path $infraDir 'core.bicep') -Parameters @{
    miNetworkLocked  = $miNetworkLocked
    location         = $Config.Location
    namePrefix       = $s.namePrefix
    tags             = $tags
    network          = $net
    appServiceSku    = $s.appService.sku
    operatorObjectId = $operator.id
    operatorIp       = $operatorIp
}
$state = [ordered]@{}
foreach ($p in $core.PSObject.Properties) { $state[$p.Name] = $p.Value.value }
Save-State 'infra' $state
Write-Done "Networks, private storage $($state.storageAccountName), App Service $($state.siteName), Bastion Developer"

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
