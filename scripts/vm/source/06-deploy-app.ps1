# Runs inside CONTOSO-SQL14 through a Run Command. Deploys the Contoso Orders site to IIS the 2014 way:
# source files copied to the server and compiled by ASP.NET at first request (App_Code + Razor views).
# The ASP.NET MVC assemblies come from nuget.org. Idempotent: skipped if the same version is deployed.
# __PAYLOAD__ is replaced by the App phase with the zipped site (base64).
param(
    [Parameter(Mandatory)][string]$AppPassword,
    [Parameter(Mandatory)][string]$PayloadHash
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

$payload = '__PAYLOAD__'
$root = 'C:\inetpub\ContosoOrders'
$marker = Join-Path $root 'deploy.version'

if ((Test-Path $marker) -and ((Get-Content $marker -Raw).Trim() -eq $PayloadHash)) {
    Write-Output "OK    Contoso Orders website already up to date ($($PayloadHash.Substring(0, 12)))"
}
else {
    $work = 'C:\Install'
    New-Item -ItemType Directory -Force -Path $work | Out-Null
    $stage = Join-Path $work 'ContosoOrders-stage'
    if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
    New-Item -ItemType Directory -Path $stage | Out-Null
    $zip = Join-Path $work 'ContosoOrders.zip'
    [IO.File]::WriteAllBytes($zip, [Convert]::FromBase64String($payload))
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $stage)

    # ASP.NET MVC 5 runtime assemblies, as a 2014 deployment would carry them in bin\.
    $bin = Join-Path $stage 'bin'
    New-Item -ItemType Directory -Force -Path $bin | Out-Null
    $cache = Join-Path $work 'nuget'
    New-Item -ItemType Directory -Force -Path $cache | Out-Null
    $packages = @(
        @{ Id = 'Microsoft.AspNet.Mvc'; Version = '5.3.0'; Lib = 'lib/net45/' },
        @{ Id = 'Microsoft.AspNet.Razor'; Version = '3.3.0'; Lib = 'lib/net45/' },
        @{ Id = 'Microsoft.AspNet.WebPages'; Version = '3.3.0'; Lib = 'lib/net45/' },
        @{ Id = 'Microsoft.Web.Infrastructure'; Version = '2.0.0'; Lib = 'lib/net40/' }
    )
    foreach ($p in $packages) {
        $file = Join-Path $cache ("{0}.{1}.nupkg" -f $p.Id, $p.Version)
        if (-not (Test-Path $file)) {
            Invoke-WebRequest -UseBasicParsing -OutFile $file -Uri ("https://www.nuget.org/api/v2/package/{0}/{1}" -f $p.Id, $p.Version)
        }
        $archive = [IO.Compression.ZipFile]::OpenRead($file)
        try {
            foreach ($entry in $archive.Entries) {
                if ($entry.FullName.StartsWith($p.Lib) -and $entry.Name.EndsWith('.dll')) {
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $bin $entry.Name), $true)
                }
            }
        }
        finally { $archive.Dispose() }
    }

    $webConfig = Join-Path $stage 'Web.config'
    [IO.File]::WriteAllText($webConfig, ([IO.File]::ReadAllText($webConfig)).Replace('__APP_PASSWORD__', $AppPassword))

    Import-Module WebAdministration
    if ((Get-WebAppPoolState -Name 'ContosoOrders').Value -ne 'Stopped') { Stop-WebAppPool -Name 'ContosoOrders' }
    for ($i = 0; $i -lt 20 -and (Get-WebAppPoolState -Name 'ContosoOrders').Value -ne 'Stopped'; $i++) { Start-Sleep -Seconds 1 }
    & robocopy.exe $stage $root /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Website copy failed (robocopy $LASTEXITCODE)." }
    Set-Content -Path $marker -Value $PayloadHash -Encoding ASCII
    Start-WebAppPool -Name 'ContosoOrders'
    Write-Output "DONE  Contoso Orders website deployed ($($PayloadHash.Substring(0, 12)))"
}

# Smoke test: the first request compiles the site, so it can take a little while.
try {
    $r = Invoke-WebRequest -UseBasicParsing -Uri 'http://localhost/Home/Health' -TimeoutSec 180
    Write-Output "INFO  Health: $($r.Content)"
}
catch {
    $body = ''
    if ($_.Exception.Response) {
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $body = $reader.ReadToEnd()
    }
    $text = ($body -replace '<[^>]+>', ' ' -replace '\s+', ' ')
    if ($text.Length -gt 2500) { $text = $text.Substring(0, 2500) }
    throw "The website does not respond: $($_.Exception.Message) $text"
}
