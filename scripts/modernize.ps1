#Requires -Version 7.2
<#
.SYNOPSIS
    Runs the Modernize CLI on the Contoso Orders repository, with the workarounds this PC needs.

.DESCRIPTION
    - Runs on the customer's code as it is on CONTOSO-SQL14: the legacy-2014 tag of contoso-orders, in its own
      git worktree (legacy-2014\contoso-orders, next to the clone of the App phase). The clone itself, on main
      with the modernization merged, is never analysed nor changed. "plan execute" works on a new branch
      modernize/to-azure-<date> of that worktree.
    - Clears the COPILOT_* variables that a Copilot CLI session sets for its child processes. Otherwise the
      Modernize CLI uses that (newer) Copilot CLI instead of its bundled one, and stops on an SDK protocol
      version mismatch.
    - Installs the .NET AppCAT tool, where the Modernize CLI expects it, from the first enabled NuGet
      source when nuget.org is not reachable (corporate networks).
    - Copies each new assessment report to artifacts/02-code-insights/ (the Modernize CLI keeps its
      outputs out of git in the application repository), and the modernization plan, after "plan create"
      or "plan execute", to artifacts/04-modernization-plan/: the next steps read them there.

.EXAMPLE
    ./scripts/modernize.ps1 assess --source . --format markdown --no-tty
    ./scripts/modernize.ps1 plan create "Move to App Service and SQL Managed Instance" --plan-name to-azure
#>
param([Parameter(ValueFromRemainingArguments)][string[]]$Arguments)

. (Join-Path $PSScriptRoot 'lib\common.ps1')
$config = Import-DemoConfig

$exe = Join-Path $env:LOCALAPPDATA 'Programs\modernize\modernize.exe'
if (-not (Test-Path -LiteralPath $exe)) { throw 'Modernize CLI not installed: winget install GitHub.Copilot.modernization.agent' }
$app = Read-State 'app'
if (-not $app -or -not (Test-Path -LiteralPath (Join-Path $app.clone '.git'))) { throw 'No contoso-orders clone: run the App phase first.' }

# .NET AppCAT, used by the assessment.
$toolPath = Join-Path $env:LOCALAPPDATA 'Microsoft\VisualStudio\AppModernizationExtension\Tools'
if (-not (Test-Path -LiteralPath (Join-Path $toolPath 'appcat.exe'))) {
    $feed = (& dotnet nuget list source --format Short 2>$null | Where-Object { $_ -match '^\s*E\s+(\S+)' } | ForEach-Object { $Matches[1] } | Select-Object -First 1)
    if (-not $feed) { $feed = 'https://api.nuget.org/v3/index.json' }
    & dotnet tool install --tool-path $toolPath --source $feed dotnet-appcat | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Cannot install dotnet-appcat from $feed." }
    Write-Done "dotnet-appcat installed from $feed"
}

# The customer's code: a worktree of the legacy-2014 tag. Analysis and planning read it as tagged; the execution
# commits on a branch of its own, from that tag.
$work = Join-Path (Split-Path $app.clone) 'legacy-2014\contoso-orders'
if (-not (Test-Path -LiteralPath (Join-Path $work '.git'))) {
    New-Item -ItemType Directory -Force -Path (Split-Path $work) | Out-Null
    & git -C $app.clone worktree prune
    & git -C $app.clone worktree add --detach $work legacy-2014 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Cannot create the worktree of legacy-2014 in $work." }
    Write-Done "Worktree of legacy-2014 for the Modernize CLI: $work"
}
$execute = $Arguments.Count -ge 2 -and $Arguments[0] -eq 'plan' -and $Arguments[1] -eq 'execute'
if ($execute) {
    if (-not (& git -C $work branch --show-current)) {
        $branch = 'modernize/to-azure-' + (Get-Date -Format 'yyyyMMdd-HHmm')
        & git -C $work checkout -b $branch 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Cannot create the branch $branch from legacy-2014." }
        Write-Done "Branch $branch, from legacy-2014"
    }
}
else {
    # Untracked outputs of the Modernize CLI (reports, plans) stay; tracked files go back to the tag.
    & git -C $work checkout --detach --force legacy-2014 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Cannot put the worktree $work back on legacy-2014." }
}
Write-Ok "Code read by the Modernize CLI: contoso-orders at $(& git -C $work describe --tags --always) ($(if ($execute) { & git -C $work branch --show-current } else { 'legacy-2014, as on CONTOSO-SQL14' }))"

$reports = Join-Path $work '.github\modernize\assessment'
$before = @(Get-ChildItem -LiteralPath $reports -Directory -ErrorAction SilentlyContinue | ForEach-Object Name)

# Child process without the variables of the calling Copilot CLI session.
$saved = @{}
Get-ChildItem env: | Where-Object { $_.Name -eq 'COPILOT_CLI' -or $_.Name -like 'COPILOT_*' } | ForEach-Object {
    $saved[$_.Name] = $_.Value
    Remove-Item "env:$($_.Name)"
}
Push-Location $work
try {
    & $exe @Arguments
    $code = $LASTEXITCODE
}
finally {
    Pop-Location
    foreach ($k in $saved.Keys) { Set-Item "env:$k" $saved[$k] }
}

$new = @(Get-ChildItem -LiteralPath $reports -Directory -ErrorAction SilentlyContinue | Where-Object { $before -notcontains $_.Name } | Sort-Object Name)
if ($new.Count -gt 0) {
    $target = Join-Path (Get-ArtifactsDir) '02-code-insights'
    if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
    Copy-Item -LiteralPath $new[-1].FullName -Destination $target -Recurse
    Protect-ArtifactPaths -Path $target -LocalPath $work -Placeholder '<contoso-orders>'
    Write-Done "Assessment report copied to artifacts/02-code-insights"
}

$planAt = [array]::IndexOf([string[]]$Arguments, '--plan-name')
if ($Arguments.Count -gt 0 -and $Arguments[0] -eq 'plan' -and $planAt -ge 0 -and $planAt + 1 -lt $Arguments.Count) {
    $planDir = Join-Path $work ".github\modernize\$($Arguments[$planAt + 1])"
    if (Test-Path -LiteralPath (Join-Path $planDir 'plan.md')) {
        $target = Join-Path (Get-ArtifactsDir) '04-modernization-plan'
        if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
        New-Item -ItemType Directory -Path $target | Out-Null
        Copy-Item -LiteralPath (Join-Path $planDir 'plan.md') -Destination $target
        $tasks = Join-Path $planDir '.metadata\tasks.json'
        if (Test-Path -LiteralPath $tasks) { Copy-Item -LiteralPath $tasks -Destination $target }
        foreach ($task in Get-ChildItem -LiteralPath $planDir -Directory | Where-Object { -not $_.Name.StartsWith('.') }) {
            $files = @(Get-ChildItem -LiteralPath $task.FullName -File | Where-Object { $_.Extension -eq '.md' -or $_.Name -eq 'final-cve-report.json' })
            if ($files) { $dest = New-Item -ItemType Directory -Force -Path (Join-Path $target $task.Name); $files | Copy-Item -Destination $dest.FullName }
        }
        Protect-ArtifactPaths -Path $target -LocalPath $work -Placeholder '<contoso-orders>'
        Write-Done 'Modernization plan copied to artifacts/04-modernization-plan'
    }
}
exit $code
