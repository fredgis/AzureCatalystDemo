#Requires -Version 7.2
# Phase Bootstrap: sign-in check, resource providers, resource group. Safe to re-run.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Bootstrap: sign-in, resource providers, resource group'
Assert-AzLogin $Config | Out-Null

$sub = $Config.SubscriptionId
$providers = @(
    'Microsoft.Sql', 'Microsoft.Migrate', 'Microsoft.OffAzure', 'Microsoft.DataMigration', 'Microsoft.Web',
    'Microsoft.KeyVault', 'Microsoft.Storage', 'Microsoft.Compute', 'Microsoft.Network', 'Microsoft.DependencyMap',
    'Microsoft.GuestConfiguration', 'Microsoft.DevTestLab', 'Microsoft.HybridCompute', 'Microsoft.AzureArcData',
    'Microsoft.ManagedIdentity', 'Microsoft.Insights'
)
$pending = @()
foreach ($p in $providers) {
    $state = (Invoke-Az @('provider', 'show', '-n', $p, '--subscription', $sub)).registrationState
    if ($state -eq 'Registered') { Write-Ok "Provider $p" }
    else {
        Invoke-Az @('provider', 'register', '-n', $p, '--subscription', $sub) -NoJson | Out-Null
        $pending += $p
        Write-Done "Provider ${p}: registration requested"
    }
}
$deadline = (Get-Date).AddMinutes(15)
while ($pending.Count -gt 0 -and (Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 15
    $pending = @($pending | Where-Object { (Invoke-Az @('provider', 'show', '-n', $_, '--subscription', $sub)).registrationState -ne 'Registered' })
}
if ($pending.Count -gt 0) { throw "Providers still registering: $($pending -join ', ')" }

$rgName = $Config.ResourceGroup
$rg = Invoke-Az @('group', 'show', '-n', $rgName, '--subscription', $sub) -AllowFailure
if ($rg) {
    if ($rg.location -ne $Config.Location) { throw "Resource group $rgName already exists in $($rg.location), not in $($Config.Location)." }
    Write-Ok "Resource group $rgName ($($rg.location))"
}
else {
    $tagArgs = @($Config.Settings.tags.PSObject.Properties | ForEach-Object { "$($_.Name)=$($_.Value)" })
    Invoke-Az (@('group', 'create', '-n', $rgName, '-l', $Config.Location, '--subscription', $sub, '--tags') + $tagArgs) | Out-Null
    Write-Done "Resource group $rgName created in $($Config.Location)"
}
