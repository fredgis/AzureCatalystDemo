#Requires -Version 7.2
# Phase Catalyst: the Azure Catalyst project of the demo, with its discovery, assessment and migration tools,
# created through Azure Resource Manager: the same resources as the portal and as Microsoft's quickstart
# template (quickstarts/microsoft.migrate/migrate-project-create). Idempotent: an existing project or tool is
# left as it is, so the discovery details that the appliance writes later are never overwritten.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Catalyst: project and tools'
Assert-AzLogin $Config | Out-Null
$s = $Config.Settings
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup
$name = $s.catalyst.projectName
$api = '2020-05-01'
$project = "https://management.azure.com/subscriptions/$sub/resourceGroups/$rg/providers/Microsoft.Migrate/migrateProjects/$name"

function Set-Arm([string]$Url, $Body) {
    $file = New-TemporaryFile
    try {
        $Body | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $file -Encoding utf8
        Invoke-Az @('rest', '--method', 'put', '--url', $Url, '--body', "@$file")
    }
    finally { Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue }
}

$existing = Invoke-Az @('rest', '--method', 'get', '--url', "$($project)?api-version=$api") -AllowFailure
if (Get-Val $existing 'id') { Write-Ok "Project $name ($($existing.location))" }
else {
    $tags = @{ 'Migrate Project' = $name }
    foreach ($t in $s.tags.PSObject.Properties) { $tags[$t.Name] = $t.Value }
    Set-Arm "$($project)?api-version=$api" @{ location = $s.catalyst.location; tags = $tags; properties = @{} } | Out-Null
    Write-Done "Project $name created ($($s.catalyst.location))"
}

$tools = @(
    @{ name = 'Servers-Discovery-ServerDiscovery'; tool = 'ServerDiscovery'; purpose = 'Discovery'; status = 'Inactive'; label = 'discovery' }
    @{ name = 'Servers-Assessment-ServerAssessment'; tool = 'ServerAssessment'; purpose = 'Assessment'; status = 'Active'; label = 'assessment' }
    @{ name = 'Servers-Migration-ServerMigration'; tool = 'ServerMigration'; purpose = 'Migration'; status = 'Active'; label = 'migration' }
)
foreach ($t in $tools) {
    $url = "$project/solutions/$($t.name)?api-version=$api"
    if (Get-Val (Invoke-Az @('rest', '--method', 'get', '--url', $url) -AllowFailure) 'id') { Write-Ok "Tool: $($t.label)"; continue }
    Set-Arm $url @{ properties = @{ tool = $t.tool; purpose = $t.purpose; goal = 'Servers'; status = $t.status } } | Out-Null
    Write-Done "Tool added: $($t.label)"
}

Write-Ok "Portal: https://portal.azure.com/#@$($Config.TenantId)/resource$(([uri]$project).AbsolutePath)/overview"
