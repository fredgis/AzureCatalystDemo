#Requires -Version 7.2
# Phase App: deploys the original Contoso Orders site to IIS on the customer's server, and publishes its
# code to its own GitHub repository (the customer's repository, used by Catalyst and the Modernize CLI).
# No build is needed on the server: like many 2014 deployments, the source is compiled by ASP.NET.
# The package travels inside a Run Command (the server is private), so the phase works without any
# public endpoint. Idempotent: the server skips the copy when the same version is already deployed,
# and the repository gets a commit only when the code changed.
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

Write-Ok 'Original website online on the customer server (port 80, private network)'

# The customer's code repository: main always holds the original version.
Write-Step 'App: original code in its GitHub repository'
$repo = $s.appRepo
$fullName = "$($repo.owner)/$($repo.name)"
$clone = [IO.Path]::GetFullPath((Join-Path $Config.Root $repo.localPath))
$appSource = Join-Path $Config.Root 'app\ContosoOrders'

& gh repo view $fullName --json name 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    & gh repo create $fullName --private --description 'Contoso Orders: order management website (ASP.NET MVC 5, SQL Server 2014)' | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Cannot create the GitHub repository $fullName." }
    Write-Done "GitHub repository $fullName created (private)"
}
else { Write-Ok "GitHub repository $fullName" }

if (-not (Test-Path -LiteralPath (Join-Path $clone '.git'))) {
    & git clone --quiet "https://github.com/$fullName.git" $clone 2>$null
    if ($LASTEXITCODE -ne 0) { throw "Cannot clone $fullName into $clone." }
    Write-Done "Local clone: $clone"
}
foreach ($key in 'user.name', 'user.email') {
    $value = & git -C $Config.Root config $key
    if ($value) { & git -C $clone config $key $value }
}
& git -C $clone fetch --quiet origin 2>$null
& git -C $clone rev-parse --verify --quiet HEAD *> $null
if ($LASTEXITCODE -ne 0) { & git -C $clone symbolic-ref HEAD refs/heads/main }
else { & git -C $clone checkout --quiet main 2>$null }

& robocopy.exe $appSource $clone /MIR /XD .git bin obj packages .vs /XF *.user /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Copy to $clone failed (robocopy $LASTEXITCODE)." }
& git -C $clone add -A
if (& git -C $clone status --porcelain) {
    & git -C $clone commit --quiet -m 'Contoso Orders: original version' -m 'Co-authored-by: Copilot <223556219+Copilot@users.noreply.github.com>'
    & git -C $clone push --quiet -u origin main 2>$null
    if ($LASTEXITCODE -ne 0) { throw "Cannot push $fullName." }
    Write-Done "Original code pushed to https://github.com/$fullName (main)"
}
else { Write-Ok "https://github.com/$fullName main holds the original code" }
$legacyCommit = (& git -C $clone rev-parse HEAD).Trim()

Save-State 'app' ([ordered]@{ version = $version; deployedAt = (Get-Date).ToString('s'); repo = "https://github.com/$fullName"; clone = $clone; legacyCommit = $legacyCommit })
