#Requires -Version 7.2
# Phase Start: starts the VMs and SQL Managed Instance before a rehearsal or the demo.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Start: starting the VMs and SQL MI'
Assert-AzLogin $Config | Out-Null
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup
$infra = Read-State 'infra'

foreach ($vm in @(Invoke-Az @('vm', 'list', '-g', $rg, '--subscription', $sub, '-d'))) {
    if ($vm.powerState -eq 'VM running') { Write-Ok "VM $($vm.name) already running"; continue }
    Invoke-Az @('vm', 'start', '-g', $rg, '-n', $vm.name, '--subscription', $sub, '--no-wait') -NoJson | Out-Null
    Write-Done "VM $($vm.name): start requested"
}

if ((Set-BastionAccess -Config $Config) -eq 'DONE') { Write-Done 'Bastion access to the VMs restored (the tenant governance had removed it)' }
else { Write-Ok 'Bastion access to the VMs' }

if ($infra) {
    $mi = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $infra.sqlMiName, '--subscription', $sub) -AllowFailure
    if (-not $mi) { Write-Skip 'No SQL MI' }
    elseif ($mi.state -eq 'Stopped') {
        Invoke-Az @('sql', 'mi', 'start', '-g', $rg, '--mi', $infra.sqlMiName, '--subscription', $sub, '--no-wait') -NoJson | Out-Null
        Write-Done "SQL MI $($infra.sqlMiName): start requested (a few minutes)"
    }
    else { Write-Ok "SQL MI $($infra.sqlMiName): $($mi.state)" }
}
