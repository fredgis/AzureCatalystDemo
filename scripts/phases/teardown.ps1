#Requires -Version 7.2
# Phase Teardown: deletes the whole resource group (VMs, SQL MI, App Service, Catalyst project...).
# Asks to type the resource group name, unless DEMO_CONFIRM_TEARDOWN already holds it.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

$rg = $Config.ResourceGroup; $sub = $Config.SubscriptionId
Write-Step "Teardown: deleting the resource group $rg"
Assert-AzLogin $Config | Out-Null

if ((Invoke-Az @('group', 'exists', '-n', $rg, '--subscription', $sub) -NoJson) -ne 'true') {
    Write-Ok "Resource group $rg already deleted"
}
else {
    $confirm = $env:DEMO_CONFIRM_TEARDOWN
    if ($confirm -ne $rg) { $confirm = Read-Host "Everything will be deleted. Type the resource group name ($rg) to confirm" }
    if ($confirm -ne $rg) { Write-Skip 'Cancelled: nothing was deleted'; return }
    Invoke-Az @('group', 'delete', '-n', $rg, '--subscription', $sub, '--yes', '--no-wait') -NoJson | Out-Null
    Write-Done "Deletion of $rg started (SQL MI can take an hour)"
}

# Local state describes deleted resources: keep only the generated passwords.
Get-ChildItem -LiteralPath (Get-StateDir) -Filter '*.json' | Where-Object Name -ne 'secrets.json' | Remove-Item -Force
Write-Ok 'Local state reset (passwords are kept)'
