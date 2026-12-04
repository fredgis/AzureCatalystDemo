# Runs inside CONTOSO-SQL14 through a Run Command. Installs IIS with ASP.NET 4.x and creates the
# ContosoOrders site on port 80 (the application itself is deployed by the App phase). Idempotent.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$features = @(
    'Web-Server', 'Web-Default-Doc', 'Web-Static-Content', 'Web-Http-Errors', 'Web-Http-Logging',
    'Web-Request-Monitor', 'Web-Asp-Net45', 'Web-Net-Ext45', 'Web-ISAPI-Ext', 'Web-ISAPI-Filter',
    'Web-Mgmt-Console', 'Web-Scripting-Tools'
)
$missing = @($features | Where-Object { (Get-WindowsFeature -Name $_).InstallState -ne 'Installed' })
if ($missing.Count -gt 0) {
    $r = Install-WindowsFeature -Name $missing
    if (-not $r.Success) { throw "IIS installation failed: $($missing -join ', ')" }
    Write-Output "DONE  IIS and ASP.NET 4.x ($($missing.Count) features)"
}
else { Write-Output 'OK    IIS and ASP.NET 4.x' }

Import-Module WebAdministration
$root = 'C:\inetpub\ContosoOrders'
New-Item -ItemType Directory -Force -Path $root | Out-Null

if (-not (Test-Path 'IIS:\AppPools\ContosoOrders')) {
    New-WebAppPool -Name 'ContosoOrders' | Out-Null
    Set-ItemProperty 'IIS:\AppPools\ContosoOrders' -Name managedRuntimeVersion -Value 'v4.0'
    Set-ItemProperty 'IIS:\AppPools\ContosoOrders' -Name managedPipelineMode -Value 0
    Write-Output 'DONE  Application pool ContosoOrders (.NET 4)'
}
else { Write-Output 'OK    Application pool ContosoOrders' }

if (-not (Get-Website -Name 'ContosoOrders')) {
    if (Get-Website -Name 'Default Web Site') {
        Stop-Website -Name 'Default Web Site'
        Set-ItemProperty 'IIS:\Sites\Default Web Site' -Name serverAutoStart -Value $false
    }
    New-Website -Name 'ContosoOrders' -PhysicalPath $root -ApplicationPool 'ContosoOrders' -Port 80 -Force | Out-Null
    Write-Output 'DONE  IIS website ContosoOrders on port 80'
}
else { Write-Output 'OK    IIS website ContosoOrders' }

if (-not (Test-Path (Join-Path $root 'Web.config')) -and -not (Test-Path (Join-Path $root 'index.html'))) {
    Set-Content -Path (Join-Path $root 'index.html') -Value '<h1>Contoso Orders</h1><p>Application not deployed yet.</p>' -Encoding UTF8
}
if ((Get-Website -Name 'ContosoOrders').State -ne 'Started') { Start-Website -Name 'ContosoOrders' }
