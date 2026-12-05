#Requires -Version 7.2
# Phase Deploy: builds the website from the contoso-orders clone (the branch currently checked out, normally
# the one produced by the Modernize CLI) and publishes it to App Service.
#   - Build: MSBuild with the Visual Studio Build Tools, publish to a folder.
#   - Publish: zip deployment through the Kudu API with a Microsoft Entra token (no publishing password).
#   - Until the cutover is done, the "coming soon" page is put back, since a clean deployment removes it.
# Idempotent: a commit already deployed is not deployed again. Evidence: artifacts/04-deploy.json.
param([Parameter(Mandatory)]$Config)

. (Join-Path $PSScriptRoot '..\lib\common.ps1')

Write-Step 'Deploy: modernized website to App Service'
Assert-AzLogin $Config | Out-Null
$infra = Read-State 'infra'
$app = Read-State 'app'
if (-not $infra -or -not $app) { throw 'Run the Infra and App phases first.' }
$sub = $Config.SubscriptionId; $rg = $Config.ResourceGroup
$clone = $app.clone

$branch = (& git -C $clone rev-parse --abbrev-ref HEAD).Trim()
$commit = (& git -C $clone rev-parse HEAD).Trim()
if (& git -C $clone status --porcelain --untracked-files=no) { throw "The contoso-orders clone has uncommitted changes on ${branch}: commit them first, so the deployed code is traceable." }
if ($commit -eq $app.legacyCommit) { Write-Attention "Branch $branch is the original code (SQL login): the website would not reach SQL MI. Check out the modernized branch first." }

# Idempotency on the content (tree), so a merge commit with the same files is not deployed again.
$tree = (& git -C $clone rev-parse 'HEAD^{tree}').Trim()
$previous = Read-State 'deploy'
if ($previous -and $previous.PSObject.Properties['tree'] -and $previous.tree -eq $tree -and (Test-SiteFile -Config $Config -Path 'Web.config')) {
    Write-Ok "Code of $branch ($($commit.Substring(0, 8))) already deployed"
    return
}

# Build and publish to a folder.
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$msbuild = & $vswhere -latest -products * -requires Microsoft.Component.MSBuild -find 'MSBuild\**\Bin\MSBuild.exe' | Select-Object -First 1
if (-not $msbuild) { throw 'MSBuild not found: install the Visual Studio Build Tools (see docs/adr/0005-modernize-on-pc.md).' }
$project = Get-ChildItem -LiteralPath $clone -Recurse -Filter '*.csproj' | Where-Object { $_.FullName -notmatch '\\(bin|obj)\\' } | Select-Object -First 1
$work = Join-Path ([IO.Path]::GetTempPath()) "contoso-deploy-$($commit.Substring(0, 8))"
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
$publish = Join-Path $work 'publish'
$log = Join-Path $work 'build.log'
New-Item -ItemType Directory -Path $publish -Force | Out-Null
& $msbuild $project.FullName /restore /nologo /verbosity:minimal "/flp:LogFile=$log;Verbosity=normal" `
    /p:Configuration=Release /p:DeployOnBuild=true /p:DeployDefaultTarget=WebPublish /p:WebPublishMethod=FileSystem `
    "/p:PublishUrl=$publish" /p:DeleteExistingFiles=true | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Build failed (MSBuild exit code $LASTEXITCODE). Log: $log" }
if (-not (Test-Path (Join-Path $publish 'Web.config'))) { throw "The publish folder has no Web.config. Log: $log" }
$zip = Join-Path $work 'site.zip'
Compress-Archive -Path (Join-Path $publish '*') -DestinationPath $zip
Write-Done ("Built {0} ({1}): {2:N0} files, {3:N1} MB" -f $branch, $commit.Substring(0, 8), (Get-ChildItem $publish -Recurse -File).Count, ((Get-Item $zip).Length / 1MB))

Invoke-Az @('webapp', 'deploy', '-g', $rg, '-n', $infra.siteName, '--subscription', $sub, '--src-path', $zip, '--type', 'zip', '--clean', 'true', '--restart', 'true') -NoJson | Out-Null
Write-Done "Deployed to App Service $($infra.siteName)"

# Before the cutover, the website stays behind the "coming soon" page.
$cutover = Read-Artifact '05-cutover.json'
if (-not [bool](Get-Val $cutover 'websiteOnline')) {
    Set-SiteOffline -Config $Config -Offline $true | Out-Null
    Write-Ok 'Coming soon page kept until the cutover'
}

Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
Save-State 'deploy' ([ordered]@{ commit = $commit; tree = $tree; branch = $branch; deployedAt = (Get-Date).ToString('s') })
Save-Artifact '04-deploy.json' ([ordered]@{
        deployedAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
        repository = $app.repo
        branch     = $branch
        commit     = $commit
        target     = 'Azure App Service (Windows), Microsoft Entra sign-in'
    })
