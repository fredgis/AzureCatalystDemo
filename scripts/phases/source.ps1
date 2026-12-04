#Requires -Version 7.2
# Phase Source: turns CONTOSO-SQL14 into the customer's server (SQL Server 2014, IIS, databases, data,
# discovery access, background activity). Every step runs through Run Command and is idempotent.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Source: customer server (SQL Server 2014, IIS, databases, discovery access)'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
if (-not $infra) { throw "Run the Infra phase first." }
$s = $Config.Settings
$vmName = $s.vm.sourceName
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup

$power = (Invoke-Az @('vm', 'get-instance-view', '-g', $rg, '-n', $vmName, '--subscription', $sub)).instanceView.statuses |
    Where-Object { $_.code -like 'PowerState/*' } | Select-Object -ExpandProperty code
if ($power -ne 'PowerState/running') {
    Invoke-Az @('vm', 'start', '-g', $rg, '-n', $vmName, '--subscription', $sub) -NoJson | Out-Null
    Write-Done "VM $vmName started"
}
else { Write-Ok "VM $vmName running" }

$saPwd = Get-DemoSecret 'sql2014-sa-password'
$appPwd = Get-DemoSecret 'sql2014-app-password'
$discPwd = Get-DemoSecret 'sql2014-discovery-password'
$scanPwd = Get-DemoSecret 'catalystscan-password'
$vmDir = Join-Path $Config.Root 'scripts\vm\source'
$applianceSubnet = $s.network.applianceSubnet

Write-Step 'SQL Server 2014 SP3 Express (10 to 20 minutes the first time)'
Invoke-VmScript -Config $Config -VmName $vmName -Name 'contoso-01-sql2014' -ScriptPath (Join-Path $vmDir '01-install-sql2014.ps1') `
    -Parameters @{ ApplianceSubnet = $applianceSubnet } -ProtectedParameters @{ SaPassword = $saPwd } -TimeoutSeconds 5400

Write-Step 'IIS and ASP.NET 4.x'
Invoke-VmScript -Config $Config -VmName $vmName -Name 'contoso-02-iis' -ScriptPath (Join-Path $vmDir '02-configure-iis.ps1')

Write-Step 'Databases, data and logins'
Invoke-VmScript -Config $Config -VmName $vmName -Name 'contoso-03-databases' -ScriptPath (Join-Path $vmDir '03-create-databases.ps1') `
    -ProtectedParameters @{ AppPassword = $appPwd; DiscoveryPassword = $discPwd }

Write-Step 'Access for the Catalyst discovery'
Invoke-VmScript -Config $Config -VmName $vmName -Name 'contoso-04-discovery' -ScriptPath (Join-Path $vmDir '04-discovery-access.ps1') `
    -Parameters @{ ApplianceSubnet = $applianceSubnet } -ProtectedParameters @{ ScanPassword = $scanPwd }

Write-Step 'Background activity (a few orders every 5 minutes)'
Invoke-VmScript -Config $Config -VmName $vmName -Name 'contoso-05-activity' -ScriptPath (Join-Path $vmDir '05-activity-generator.ps1')

Write-Step 'Tools for the validation skill (go-sqlcmd, Copilot CLI, Azure CLI)'
Invoke-VmScript -Config $Config -VmName $vmName -Name 'contoso-40-validation-tools' -TimeoutSeconds 2400 `
    -ScriptPath (Join-Path $vmDir '40-validation-tools.ps1')

Write-Ok "Customer server ready: $vmName ($($s.vm.sourcePrivateIp))"

