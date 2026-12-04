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

Write-Step 'Azure Catalyst project'
$projects = @(Invoke-Az @('resource', 'list', '-g', $rg, '--subscription', $sub, '--resource-type', 'Microsoft.Migrate/migrateProjects') | Where-Object { $_ })
if ($projects.Count -eq 0) {
    Write-Attention 'No Catalyst project in the resource group yet. Manual step (5 minutes), see docs/06-preparation.md, step 6:'
    Write-Host "        1. Azure portal > Azure Catalyst > create a project in $rg."
    Write-Host '        2. Discover > physical servers > appliance name "contosoappl" > Generate key.'
    Write-Host '        3. Run again: ./scripts/demo.ps1 -Phase Appliance'
    return
}
Write-Ok "Project: $($projects[0].name)"

# Key generation creates a Key Vault, made private by the tenant policy: give the appliance a private path.
$vaults = @(Invoke-Az @('keyvault', 'list', '-g', $rg, '--subscription', $sub) | Where-Object { $_ })
if ($vaults.Count -eq 0) {
    Write-Attention 'Appliance key not generated yet (no Key Vault created by Catalyst). Generate the key in the portal, then run this phase again.'
    return
}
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

Save-State 'appliance' ([ordered]@{ project = $projects[0].name; keyVaults = @($vaults.name); checkedAt = (Get-Date).ToString('s') })

Write-Step 'Registration and discovery (manual step, 10 minutes, see docs/06-preparation.md, step 8)'
Write-Host "        1. Portal > VM $vmName > Connect > Bastion. User $($s.vm.adminUser), password: ./scripts/secret.ps1 vm-admin-password"
Write-Host '        2. On the desktop: Azure Migrate Appliance Configuration Manager. Paste the project key, then Login (device code).'
Write-Host '        3. Windows server credentials: catalystscan / ./scripts/secret.ps1 catalystscan-password'
Write-Host '        4. SQL Server credentials: catalyst_discovery / ./scripts/secret.ps1 sql2014-discovery-password'
Write-Host "        5. Discovery source: $($s.vm.sourcePrivateIp) (Windows Server), then Start discovery."
