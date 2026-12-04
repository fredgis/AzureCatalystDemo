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

# The portal also registers the tools on the project: without it, the project menus stay greyed out.
$registered = @((Invoke-Az @('rest', '--method', 'get', '--url', "$($project)?api-version=$api")).properties.registeredTools)
foreach ($t in $tools) {
    if ($registered -contains $t.tool) { Write-Ok "Tool registered on the project: $($t.label)"; continue }
    $toolFile = New-TemporaryFile
    try {
        Set-Content -LiteralPath $toolFile -Value (@{ tool = $t.tool } | ConvertTo-Json) -Encoding utf8
        Invoke-Az @('rest', '--method', 'post', '--url', "$project/registerTool?api-version=$api", '--body', "@$toolFile") | Out-Null
    }
    finally { Remove-Item -LiteralPath $toolFile -ErrorAction SilentlyContinue }
    Write-Done "Tool registered on the project: $($t.label)"
}

Write-Ok "Portal: https://portal.azure.com/#@$($Config.TenantId)/resource$(([uri]$project).AbsolutePath)/overview"

# Discovery prerequisites, what the portal's "Generate key" creates for physical servers: the Key Vault and
# the server site of the appliance, the master site (SQL Server and web apps discovery), the assessment
# project, the appliance entry in the discovery tool. Then the project key the appliance asks for.
$appl = $s.catalyst.applianceName
Write-Step "Catalyst: appliance $appl and its key"
$location = $s.catalyst.location
$suffix = ((Read-State 'infra').sqlMiName -split '-')[-1]
$providers = "https://management.azure.com/subscriptions/$sub/resourceGroups/$rg/providers"
$tagObj = @{}; foreach ($t in $s.tags.PSObject.Properties) { $tagObj[$t.Name] = $t.Value }

function Set-ArmIfMissing([string]$Label, [string]$Url, $Body) {
    $current = Invoke-Az @('rest', '--method', 'get', '--url', $Url) -AllowFailure
    if (Get-Val $current 'id') { Write-Ok $Label; return $current }
    $created = Set-Arm $Url $Body
    Write-Done "$Label created"
    return $created
}

$kvName = "$appl$($suffix)kv"
$kv = Invoke-Az @('keyvault', 'show', '-n', $kvName, '-g', $rg, '--subscription', $sub) -AllowFailure
if ($kv) { Write-Ok "Key Vault $kvName" }
else {
    $kvArgs = @('keyvault', 'create', '-n', $kvName, '-g', $rg, '-l', $location, '--subscription', $sub, '--enable-rbac-authorization', 'true', '--tags')
    $kvArgs += @($tagObj.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" })
    $kv = Invoke-Az $kvArgs
    Write-Done "Key Vault $kvName created (private: the Appliance phase gives the appliance a private endpoint)"
}
$kvId = $kv.id; $kvUrl = $kv.properties.vaultUri

$siteName = "$($appl)site"
$site = Set-ArmIfMissing "Server site $siteName" "$providers/Microsoft.OffAzure/ServerSites/$($siteName)?api-version=2024-07-01-preview" @{
    location = $location; tags = $tagObj
    properties = @{ discoverySolutionId = "$(([uri]$project).AbsolutePath)/Solutions/Servers-Discovery-ServerDiscovery"; applianceName = $appl }
}
$siteId = $site.id

$masterName = "$($name -replace '[^A-Za-z0-9]', '')mastersite"
$masterUrl = "$providers/Microsoft.OffAzure/MasterSites/$($masterName)?api-version=2024-12-01-preview"
$master = Invoke-Az @('rest', '--method', 'get', '--url', $masterUrl) -AllowFailure
$projectId = ([uri]$project).AbsolutePath
if ((Get-Val $master 'id') -and (Get-Val $master 'properties.migrateProjectId') -and (@($master.properties.sites) -match [regex]::Escape($siteName))) { Write-Ok "Master site $masterName" }
else {
    $master = Set-Arm $masterUrl @{ location = $location; tags = $tagObj; properties = @{ allowMultipleSites = $true; sites = @($siteId); publicNetworkAccess = 'Enabled'; migrateProjectId = $projectId } }
    Write-Done "Master site $masterName (SQL Server and web apps discovery)"
}

$assessName = "$($name -replace '[^A-Za-z0-9]', '')project"
$assess = Set-ArmIfMissing "Assessment project $assessName" "$providers/Microsoft.Migrate/assessmentProjects/$($assessName)?api-version=2024-01-01-preview" @{
    location = $location; tags = $tagObj
    properties = @{ assessmentSolutionId = "$projectId/Solutions/Servers-Assessment-ServerAssessment"; projectStatus = 'Active'; publicNetworkAccess = 'Enabled' }
}

# The tools record which site and assessment project the appliance works with; the appliance reads them at
# registration, with API version 2019-06-01, and writes its own details back the same way.
function Update-SolutionDetails([string]$Solution, [scriptblock]$Change, [string]$Status) {
    $url = "$project/solutions/$($Solution)?api-version=2019-06-01"
    $current = Invoke-Az @('rest', '--method', 'get', '--url', $url)
    $details = [ordered]@{ extendedDetails = [ordered]@{} }
    $existing = Get-Val $current 'properties.details'
    if ($existing) { foreach ($p in $existing.PSObject.Properties) { $details[$p.Name] = $p.Value } }
    $ext = [ordered]@{}
    if ($existing -and $existing.PSObject.Properties['extendedDetails'] -and $existing.extendedDetails) { foreach ($p in $existing.extendedDetails.PSObject.Properties) { $ext[$p.Name] = $p.Value } }
    $changed = & $Change $ext
    $statusChanged = $Status -and "$(Get-Val $current 'properties.status')" -ne $Status
    if (-not $changed -and -not $statusChanged) { return $false }
    $details.extendedDetails = $ext
    $props = [ordered]@{}
    foreach ($p in $current.properties.PSObject.Properties) { $props[$p.Name] = $p.Value }
    $props.details = $details
    if ($Status) { $props.status = $Status }
    Set-Arm $url @{ properties = $props } | Out-Null
    return $true
}

# Entry format of the appliance code (SiteToApplianceMap): the booleans must not be null.
$mapEntry = [ordered]@{
    ApplianceName = $appl; SiteId = $siteId; KeyVaultId = $kvId; KeyVaultUrl = $kvUrl; ApplianceDetails = $null; CertificateContents = $null
    AadAppDetails = $null; ScaleOutList = $null; isV2Site = $false; supportAzStackTarget = $false; supportAzStackTarget2 = $false; azureLocalCredentialData = $null
}
$discoveryChanged = Update-SolutionDetails 'Servers-Discovery-ServerDiscovery' {
    param($ext)
    $map = @()
    if ($ext.Contains('applianceNameToSiteIdMapV3') -and $ext['applianceNameToSiteIdMapV3']) { $map = @($ext['applianceNameToSiteIdMapV3'] | ConvertFrom-Json) }
    if (@($map | Where-Object { $_ -and $_.PSObject.Properties[$appl] }).Count -gt 0) { return $false }
    $map += [pscustomobject]@{ $appl = $mapEntry }
    $ext['applianceNameToSiteIdMapV3'] = ConvertTo-Json -InputObject @($map) -Depth 10 -Compress
    $ext['keyVaultId'] = $kvId
    $ext['keyVaultUrl'] = $kvUrl
    $ext['masterSiteId'] = $master.id
    return $true
} -Status 'Active'
if ($discoveryChanged) { Write-Done "Discovery tool: appliance $appl mapped to $siteName" } else { Write-Ok "Discovery tool knows appliance $appl" }
$assessChanged = Update-SolutionDetails 'Servers-Assessment-ServerAssessment' {
    param($ext)
    if ($ext.Contains('projectId') -and $ext['projectId'] -eq $assess.id) { return $false }
    $ext['projectId'] = $assess.id
    return $true
}
if ($assessChanged) { Write-Done 'Assessment tool linked to its assessment project' } else { Write-Ok 'Assessment tool linked to its assessment project' }

# The key: appliance;cloud;tenant;subscription;resource group;project;one-time key;master site key;
# discovery endpoint;region;private endpoint. The two keys come from the master site, as in the portal.
$nonceFile = New-TemporaryFile
try {
    Set-Content -LiteralPath $nonceFile -Value (@{ applianceName = $appl } | ConvertTo-Json) -Encoding utf8
    $nonce = (Invoke-Az @('rest', '--method', 'post', '--url', "$providers/Microsoft.OffAzure/MasterSites/$masterName/applianceRegistrationInfo?api-version=2024-12-01-preview", '--body', "@$nonceFile")).properties.appendedNonce
}
finally { Remove-Item -LiteralPath $nonceFile -ErrorAction SilentlyContinue }
$endpoint = "$($site.properties.serviceEndpoint)".TrimEnd('/')
$key = @($appl, 'PROD', $Config.TenantId, $sub, $rg, $name, $nonce, $endpoint, $location, 'false') -join ';'
if (@($key -split ';').Count -ne 11) { throw "Unexpected appliance key format ($(@($key -split ';').Count) parts)" }
Save-State 'catalyst' ([ordered]@{
        project = $name; appliance = $appl; siteId = $siteId; masterSiteId = $master.id; assessmentProjectId = $assess.id
        keyVaultId = $kvId; projectKey = $key; keyGeneratedAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
    })
Write-Ok 'Appliance key ready (kept in .state/catalyst.json; the Appliance phase registers the appliance with it)'
