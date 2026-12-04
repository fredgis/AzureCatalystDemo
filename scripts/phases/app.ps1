#Requires -Version 7.2
# Phase App: deploys the original Contoso Orders site to IIS on the customer's server.
# No build is needed: like many 2014 deployments, the source is compiled by ASP.NET on the server.
# The package travels inside a Run Command (the server is private), so the phase works without any
# public endpoint. Idempotent: the server skips the copy when the same version is already deployed.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'App: deploying the original website to IIS'
Assert-AzLogin $Config | Out-Null
$s = $Config.Settings
$siteDir = Join-Path $Config.Root 'app\ContosoOrders\ContosoOrders'

# Files that make the deployed site (no project file, no build output).
$include = @('Global.asax', 'Web.config', 'App_Code\*.cs', 'Views\*', 'Content\*')
$files = foreach ($pattern in $include) { Get-ChildItem -Path (Join-Path $siteDir $pattern) -File -Recurse }
$files = $files | Sort-Object FullName -Unique

# Version = hash of the file contents, so the same source always gives the same version.
$sha = [Security.Cryptography.SHA256]::Create()
$manifest = ($files | ForEach-Object {
        $rel = $_.FullName.Substring($siteDir.Length + 1).Replace('\', '/')
        $hash = [Convert]::ToHexString($sha.ComputeHash([IO.File]::ReadAllBytes($_.FullName)))
        "$rel $hash"
    }) -join "`n"
$version = [Convert]::ToHexString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($manifest))).ToLowerInvariant()

$tmp = Join-Path ([IO.Path]::GetTempPath()) "contoso-app-$version"
if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $stage = Join-Path $tmp 'site'
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($siteDir.Length + 1)
        $dest = Join-Path $stage $rel
        New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
        Copy-Item -LiteralPath $f.FullName -Destination $dest
    }
    $zip = Join-Path $tmp 'site.zip'
    Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
    $payload = [Convert]::ToBase64String([IO.File]::ReadAllBytes($zip))
    Write-Ok ("Website package: {0} files, {1:N0} KB, version {2}" -f $files.Count, ($payload.Length / 1KB), $version.Substring(0, 12))

    $template = Get-Content -Raw -LiteralPath (Join-Path $Config.Root 'scripts\vm\source\06-deploy-app.ps1')
    $script = Join-Path $tmp 'deploy.ps1'
    Set-Content -LiteralPath $script -Value ($template.Replace('__PAYLOAD__', $payload)) -Encoding utf8

    Invoke-VmScript -Config $Config -VmName $s.vm.sourceName -Name 'contoso-06-app' -ScriptPath $script `
        -Parameters @{ PayloadHash = $version } -ProtectedParameters @{ AppPassword = (Get-DemoSecret 'sql2014-app-password') } -TimeoutSeconds 1800
}
finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }

Save-State 'app' ([ordered]@{ version = $version; deployedAt = (Get-Date).ToString('s') })
Write-Ok 'Original website online on the customer server (port 80, private network)'
