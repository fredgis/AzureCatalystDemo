# Runs inside CONTOSO-SQL14 through a Run Command. Installs what the validate-post-migration-data skill
# needs on this server, where it can use Windows authentication to SQL Server 2014 and reach SQL MI over
# the private network: go-sqlcmd, Node.js 22 with the Copilot CLI (machine-wide), and the Azure CLI (for
# the Microsoft Entra token to SQL MI). Sign-ins stay manual (device code). Idempotent.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem
$work = 'C:\Install'
New-Item -ItemType Directory -Force -Path $work | Out-Null

function Add-MachinePath([string]$Dir, [switch]$First) {
    $path = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    if (($path -split ';') -notcontains $Dir) {
        $new = if ($First) { "$Dir;$path" } else { "$($path.TrimEnd(';'));$Dir" }
        [Environment]::SetEnvironmentVariable('Path', $new, 'Machine')
    }
    if (($env:Path -split ';') -notcontains $Dir) { $env:Path = "$Dir;$env:Path" }
}

# go-sqlcmd, first on the PATH (the SQL Server 2014 sqlcmd stays installed behind it).
$sqlcmdDir = 'C:\Tools\go-sqlcmd'
if (-not (Test-Path (Join-Path $sqlcmdDir 'sqlcmd.exe'))) {
    $release = Invoke-RestMethod -UseBasicParsing 'https://api.github.com/repos/microsoft/go-sqlcmd/releases/latest'
    $asset = $release.assets | Where-Object { $_.name -eq 'sqlcmd-windows-amd64.zip' } | Select-Object -First 1
    $zip = Join-Path $work $asset.name
    Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile $zip
    New-Item -ItemType Directory -Force -Path $sqlcmdDir | Out-Null
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $sqlcmdDir)
    Write-Output "DONE  go-sqlcmd $($release.tag_name)"
}
else { Write-Output 'OK    go-sqlcmd' }
Add-MachinePath $sqlcmdDir -First

# Node.js 22 LTS.
$node = 'C:\Program Files\nodejs\node.exe'
if (-not (Test-Path $node)) {
    $version = ((Invoke-RestMethod -UseBasicParsing 'https://nodejs.org/dist/index.json') | Where-Object { $_.version -like 'v22.*' } | Select-Object -First 1).version
    $msi = Join-Path $work "node-$version-x64.msi"
    Invoke-WebRequest -UseBasicParsing -Uri "https://nodejs.org/dist/$version/node-$version-x64.msi" -OutFile $msi
    $p = Start-Process msiexec.exe -ArgumentList @('/i', "`"$msi`"", '/qn', '/norestart') -Wait -PassThru
    if ($p.ExitCode -notin 0, 3010) { throw "Node.js installation failed (msiexec $($p.ExitCode))." }
    Write-Output "DONE  Node.js $version"
}
else { Write-Output "OK    Node.js $(& $node --version)" }
Add-MachinePath 'C:\Program Files\nodejs'

# Copilot CLI, installed machine-wide next to Node.js so every user gets it.
$copilot = 'C:\Program Files\nodejs\copilot.cmd'
if (-not (Test-Path $copilot)) {
    # npm writes notices to stderr, which Windows PowerShell would turn into errors: run it through cmd.
    $log = Join-Path $work 'npm-copilot.log'
    & cmd.exe /c "`"C:\Program Files\nodejs\npm.cmd`" install -g @github/copilot --prefix `"C:\Program Files\nodejs`" --no-fund --no-audit > `"$log`" 2>&1"
    if (-not (Test-Path $copilot)) { throw "Copilot CLI installation failed (npm exit code $LASTEXITCODE): $((Get-Content $log -Tail 5) -join ' ')" }
    Write-Output 'DONE  Copilot CLI'
}
else { Write-Output 'OK    Copilot CLI' }

# Azure CLI, for the Microsoft Entra token to SQL Managed Instance.
$az = 'C:\Program Files\Microsoft SDKs\Azure\CLI2\wbin\az.cmd'
if (-not (Test-Path $az)) {
    $msi = Join-Path $work 'azure-cli.msi'
    Invoke-WebRequest -UseBasicParsing -Uri 'https://aka.ms/installazurecliwindowsx64' -OutFile $msi
    $p = Start-Process msiexec.exe -ArgumentList @('/i', "`"$msi`"", '/qn', '/norestart') -Wait -PassThru
    if ($p.ExitCode -notin 0, 3010) { throw "Azure CLI installation failed (msiexec $($p.ExitCode))." }
    Write-Output 'DONE  Azure CLI'
}
else { Write-Output 'OK    Azure CLI' }

Write-Output ("INFO  sqlcmd: " + (& (Join-Path $sqlcmdDir 'sqlcmd.exe') --version 2>&1 | Select-Object -First 1))
