#Requires -Version 7.2
# Phase Appliance: installs the Azure Catalyst appliance on CONTOSO-APPL and prepares its private access
# to the Key Vault that Catalyst creates with the project key. Idempotent: run it again after each manual
# step, it shows what is done and what comes next.
#
# On an Azure VM, the appliance installer turns off the Azure guest agent and blocks the instance
# metadata endpoint, on purpose, so that the appliance behaves like an on-premises machine. Run Command
# then stops working on that VM: progress is followed from the customer server, on the same network.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Appliance: installation and registration prerequisites'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
if (-not $infra) { throw 'Run the Infra phase first.' }
$s = $Config.Settings
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup
$vmName = $s.vm.applianceName

function Get-VmView([string]$Name) { (Invoke-Az @('vm', 'get-instance-view', '-g', $rg, '-n', $Name, '--subscription', $sub)).instanceView }
foreach ($name in @($s.vm.sourceName, $vmName)) {
    $power = (Get-VmView $name).statuses | Where-Object { $_.code -like 'PowerState/*' } | Select-Object -ExpandProperty code
    if ($power -ne 'PowerState/running') {
        Invoke-Az @('vm', 'start', '-g', $rg, '-n', $name, '--subscription', $sub) -NoJson | Out-Null
        Write-Done "VM $name started"
    }
    else { Write-Ok "VM $name running" }
}

# The configuration manager listens on 44368 once the appliance is installed; checked from the customer server.
function Test-ApplianceListening {
    $out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'probe-appliance' -PassThru -TimeoutSeconds 120 `
        -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\80-probe-appliance.ps1') -Parameters @{ ApplianceIp = $s.vm.appliancePrivateIp }
    $line = $out -split "`n" | Where-Object { $_.Trim().StartsWith('{') } | Select-Object -Last 1
    return [bool]($line -and ($line | ConvertFrom-Json).configManagerListening)
}

Write-Step 'Appliance software (20 to 40 minutes the first time: 800 MB package)'
if (Test-ApplianceListening) {
    Write-Ok 'Appliance installed (configuration manager listening on port 44368)'
}
else {
    $agent = (Get-VmView $vmName).vmAgent.statuses | Select-Object -First 1 -ExpandProperty displayStatus
    if ($agent -ne 'Ready') {
        throw "The appliance is not installed and the VM agent of $vmName is off. Install it from a Bastion session: C:\Install\AzureMigrateInstaller\AzureMigrateInstaller.ps1 -Scenario Physical -Cloud Public -PrivateEndpoint:`$false"
    }
    Invoke-VmScript -Config $Config -VmName $vmName -Name 'appliance-01-install' -NoWait -TimeoutSeconds 5400 `
        -ScriptPath (Join-Path $Config.Root 'scripts\vm\appliance\01-install-appliance.ps1')
    Write-Done 'Installer started. It turns off the Azure guest agent of this VM by design: progress is checked from the customer server.'
    $deadline = (Get-Date).AddMinutes(75)
    do {
        Start-Sleep -Seconds 60
        $ready = Test-ApplianceListening
        Write-Host "        $(Get-Date -Format 'HH:mm') configuration manager listening: $ready"
    } until ($ready -or (Get-Date) -gt $deadline)
    if (-not $ready) { throw 'Appliance installation not finished after 75 minutes. In a Bastion session, read C:\Install\appliance-install.log.' }
    Write-Done 'Appliance installed'
}
# Note: the installation Run Command never reports back (the agent is off). It stays "running" until its
# own timeout; do not delete it, a deletion would also wait for the agent.

Write-Step 'Azure Catalyst project and appliance key'
$cat = Read-State 'catalyst'
if (-not $cat -or -not $cat.projectKey) { throw 'Run the Catalyst phase first: ./scripts/demo.ps1 -Phase Catalyst' }
Write-Ok "Project $($cat.project), appliance $($cat.appliance)"

# The appliance Key Vault is private (tenant policy): give the appliance a private path to it.
$vaults = @(Invoke-Az @('keyvault', 'list', '-g', $rg, '--subscription', $sub) | Where-Object { $_ })
$onpremVnetId = ($infra.applianceSubnetId -split '/subnets/')[0]
$tags = @{}; $s.tags.PSObject.Properties | ForEach-Object { $tags[$_.Name] = $_.Value }
$paramFile = Join-Path (Get-StateDir) 'params-catalyst-keyvault.json'
@{
    '$schema'      = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'
    contentVersion = '1.0.0.0'
    parameters     = @{
        tags              = @{ value = $tags }
        keyVaultNames     = @{ value = @($vaults.name) }
        applianceSubnetId = @{ value = $infra.applianceSubnetId }
        onpremVnetId      = @{ value = $onpremVnetId }
    }
} | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $paramFile -Encoding utf8
try {
    Invoke-Az @('deployment', 'group', 'create', '-g', $rg, '--subscription', $sub, '-n', 'catalyst-keyvault',
        '-f', (Join-Path $Config.Root 'infra\catalyst-keyvault.bicep'), '-p', "@$paramFile") | Out-Null
}
finally { Remove-Item -LiteralPath $paramFile -ErrorAction SilentlyContinue }
Write-Ok "Catalyst Key Vault reachable privately from the appliance: $(@($vaults.name) -join ', ')"

# Registration and discovery, driven from the customer server through the configuration manager API
# (scripts/vm/source/81-appliance-register.ps1): no Bastion, no portal. The only manual gesture is the
# device-code sign-in, once, that Microsoft requires to register an appliance.
Write-Step 'Appliance registration and discovery'
$siteUrl = "https://management.azure.com$($cat.siteId)"
function Get-Discovery {
    $site = Invoke-Az @('rest', '--method', 'get', '--url', "$($siteUrl)?api-version=2024-07-01-preview")
    $machines = @((Invoke-Az @('rest', '--method', 'get', '--url', "$siteUrl/machines?api-version=2024-07-01-preview") -AllowFailure).value | Where-Object { $_ })
    [pscustomobject]@{ Heartbeat = Get-Val $site 'properties.agentDetails.lastHeartBeatUtc'; Machines = $machines }
}
$state = Get-Discovery
if ($state.Heartbeat -and $state.Machines.Count -gt 0) {
    Write-Ok "Appliance registered (last signal $($state.Heartbeat) UTC)"
    Write-Ok "Discovered: $(@($state.Machines | ForEach-Object { $_.properties.displayName }) -join ', ')"
    # The guest discovery (software inventory, then SQL Server, web apps, dependencies): its Windows (Non-domain)
    # credential and its switch, on the way the page sets it on a physical appliance. Checked or repaired, every time.
    Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'appliance-register' -TimeoutSeconds 600 -PassThru `
        -ScriptPath (Join-Path $Config.Root 'scripts\vm\source\81-appliance-register.ps1') `
        -Parameters @{ Step = 'inventory'; ApplianceIp = $s.vm.appliancePrivateIp; AdminUser = "$vmName\$($s.vm.adminUser)"; WindowsUser = "$($s.vm.sourceName)\catalystscan" } `
        -ProtectedParameters @{ AdminPassword = (Get-DemoSecret 'vm-admin-password'); WindowsPassword = (Get-DemoSecret 'catalystscan-password') } | Out-Null
    # A credential added while the device-code sign-in of the configuration manager has expired stays on the
    # appliance and never reaches Azure: the guest discovery then waits.
    $runAs = @((Invoke-Az @('rest', '--method', 'get', '--url', "$siteUrl/runasaccounts?api-version=2024-07-01-preview") -AllowFailure).value | ForEach-Object { $_.properties.displayName })
    if ($runAs -contains 'contosoinventory') { Write-Ok 'Guest discovery: Windows credential in Azure, switch on (Manual, as the page sets it on a physical appliance)' }
    else { Write-Attention "Guest discovery credential not in Azure yet: sign in again in the configuration manager (https://$($s.vm.appliancePrivateIp):44368, section 1, through Bastion), then run this phase again." }
}
else {
    $script = Join-Path $Config.Root 'scripts\vm\source\81-appliance-register.ps1'
    $common = @{ ApplianceIp = $s.vm.appliancePrivateIp; AdminUser = "$vmName\$($s.vm.adminUser)" }
    $secrets = @{ AdminPassword = (Get-DemoSecret 'vm-admin-password'); ProjectKey = $cat.projectKey }
    $out = Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'appliance-register' -ScriptPath $script -TimeoutSeconds 900 -PassThru `
        -Parameters ($common + @{ Step = 'start' }) -ProtectedParameters $secrets
    $line = @($out -split "`n" | Where-Object { $_ -like 'DEVICECODE *' }) | Select-Object -Last 1
    if (-not $line) { throw "The appliance gave no sign-in code:`n$out" }
    $code = ($line -split ' ')[1]; $url = ($line -split ' ')[2]
    Save-State 'signin' ([ordered]@{ purpose = 'Azure Catalyst appliance registration'; code = $code; url = $url; expiresAt = (Get-Date).AddMinutes(15).ToUniversalTime().ToString('s') + 'Z' })
    Write-Attention "Sign-in for the appliance, once: open $url and enter the code $code"
    Write-Attention "Account: the demo administrator of the tenant. The app shown is Microsoft Azure PowerShell, used by the appliance."
    Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'appliance-register-finish' -ScriptPath $script -TimeoutSeconds 5400 -NoWait `
        -Parameters ($common + @{ Step = 'finish'; Register = $(if ($state.Heartbeat) { 'false' } else { 'true' }); ServerIp = $s.vm.sourcePrivateIp; WindowsUser = "$($s.vm.sourceName)\catalystscan"; SqlUser = 'catalyst_discovery' }) `
        -ProtectedParameters ($secrets + @{ WindowsPassword = (Get-DemoSecret 'catalystscan-password'); SqlPassword = (Get-DemoSecret 'sql2014-discovery-password') })
    $deadline = (Get-Date).AddMinutes(40)
    do {
        Start-Sleep -Seconds 30
        $state = Get-Discovery
        Write-Host "        $(Get-Date -Format 'HH:mm') signal: $(if ($state.Heartbeat) { 'yes' } else { 'not yet' }), servers discovered: $($state.Machines.Count)"
    } until (($state.Heartbeat -and $state.Machines.Count -gt 0) -or (Get-Date) -gt $deadline)
    Remove-Item -LiteralPath (Join-Path (Get-StateDir) 'signin.json') -ErrorAction SilentlyContinue
    if (-not $state.Heartbeat) { throw 'The appliance is not registered after 40 minutes. Log on the customer server: C:\ProgramData\ContosoCatalyst\appliance-register.log' }
    if ($state.Machines.Count -eq 0) { throw 'Registered, but no server discovered yet. Log on the customer server: C:\ProgramData\ContosoCatalyst\appliance-register.log' }
    Write-Done "Appliance registered and discovery started: $(@($state.Machines | ForEach-Object { $_.properties.displayName }) -join ', ')"
}
Save-State 'appliance' ([ordered]@{ project = $cat.project; keyVaults = @($vaults.name); registered = [bool]$state.Heartbeat; discovered = $state.Machines.Count; checkedAt = (Get-Date).ToString('s') })
Write-Ok 'SQL Server inventory and web apps follow within about 30 minutes; performance history builds up over hours.'

