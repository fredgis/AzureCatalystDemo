#Requires -Version 7.2
# Phase Stop: stops what is billed by the hour (VMs, SQL Managed Instance). Nothing is deleted.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Stop: shutting down the VMs and SQL MI'
Assert-AzLogin $Config | Out-Null
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup
$infra = Read-State 'infra'

foreach ($vm in @(Invoke-Az @('vm', 'list', '-g', $rg, '--subscription', $sub, '-d'))) {
    if ($vm.powerState -eq 'VM deallocated') { Write-Ok "VM $($vm.name) already stopped"; continue }
    Invoke-Az @('vm', 'deallocate', '-g', $rg, '-n', $vm.name, '--subscription', $sub, '--no-wait') -NoJson | Out-Null
    Write-Done "VM $($vm.name): shutdown started"
}

if ($infra) {
    $mi = Invoke-Az @('sql', 'mi', 'show', '-g', $rg, '-n', $infra.sqlMiName, '--subscription', $sub) -AllowFailure
    if (-not $mi) { Write-Skip 'No SQL MI' }
    elseif ($mi.state -eq 'Ready') {
        Invoke-Az @('sql', 'mi', 'stop', '-g', $rg, '--mi', $infra.sqlMiName, '--subscription', $sub, '--no-wait') -NoJson | Out-Null
        Write-Done "SQL MI $($infra.sqlMiName): stop started"
    }
    else { Write-Ok "SQL MI $($infra.sqlMiName): $($mi.state)" }
}
Write-Ok 'Still billed while stopped: disks, App Service B1, private endpoints (a few euros per month)'
