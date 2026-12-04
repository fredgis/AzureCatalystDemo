# Runs inside CONTOSO-SQL14 (Windows PowerShell 5.1, as SYSTEM) through a Run Command.
# Installs SQL Server 2014 SP3 Express as the default instance, TCP 1433, mixed authentication.
# Idempotent: nothing is reinstalled if the instance already exists.
param(
    [Parameter(Mandatory)][string]$SaPassword,
    [string]$ApplianceSubnet = '10.10.2.0/24'
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# SQL Server 2014 setup requires .NET Framework 3.5 for the database engine.
if ((Get-WindowsFeature -Name NET-Framework-Core).InstallState -ne 'Installed') {
    $r = Install-WindowsFeature -Name NET-Framework-Core
    if (-not $r.Success) { throw '.NET Framework 3.5 installation failed.' }
    Write-Output 'DONE  .NET Framework 3.5'
}
else { Write-Output 'OK    .NET Framework 3.5' }

if (-not (Get-Service -Name 'MSSQLSERVER' -ErrorAction SilentlyContinue)) {
    $dir = 'C:\Install'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $media = Join-Path $dir 'SQLEXPR_x64_ENU.exe'
    if (-not (Test-Path $media)) {
        Invoke-WebRequest -UseBasicParsing -OutFile $media `
            -Uri 'https://download.microsoft.com/download/3/9/f/39f968fa-debb-4960-8f9e-0e7bb3035959/SQLEXPR_x64_ENU.exe'
    }
    $extract = Join-Path $dir 'SQL2014'
    if (-not (Test-Path (Join-Path $extract 'SETUP.EXE'))) {
        Start-Process -FilePath $media -ArgumentList "/q /x:$extract" -Wait
    }
    $setupArgs = @(
        '/Q', '/ACTION=Install', '/IACCEPTSQLSERVERLICENSETERMS', '/FEATURES=SQLENGINE',
        '/INSTANCENAME=MSSQLSERVER', '/SQLSYSADMINACCOUNTS="BUILTIN\Administrators"',
        '/SECURITYMODE=SQL', "/SAPWD=`"$SaPassword`"", '/TCPENABLED=1', '/NPENABLED=0',
        '/UPDATEENABLED=0', '/BROWSERSVCSTARTUPTYPE=Disabled'
    )
    $p = Start-Process -FilePath (Join-Path $extract 'SETUP.EXE') -ArgumentList $setupArgs -Wait -PassThru
    if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) {
        throw "SQL Server setup: exit code $($p.ExitCode). Log: C:\Program Files\Microsoft SQL Server\120\Setup Bootstrap\Log"
    }
    Write-Output 'DONE  SQL Server 2014 SP3 Express (default instance)'
}
else { Write-Output 'OK    SQL Server 2014 already installed' }

# Static TCP port 1433 on all addresses.
$tcpKey = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL12.MSSQLSERVER\MSSQLServer\SuperSocketNetLib\Tcp'
$ipAll = Join-Path $tcpKey 'IPAll'
$changed = $false
if ((Get-ItemProperty -Path $tcpKey).Enabled -ne 1) { Set-ItemProperty -Path $tcpKey -Name Enabled -Value 1; $changed = $true }
if ((Get-ItemProperty -Path $ipAll).TcpPort -ne '1433') { Set-ItemProperty -Path $ipAll -Name TcpPort -Value '1433'; $changed = $true }
if ((Get-ItemProperty -Path $ipAll).TcpDynamicPorts -ne '') { Set-ItemProperty -Path $ipAll -Name TcpDynamicPorts -Value ''; $changed = $true }
if ($changed) { Restart-Service -Name MSSQLSERVER -Force; Write-Output 'DONE  Static TCP port 1433' }
else { Write-Output 'OK    Static TCP port 1433' }
if ((Get-Service MSSQLSERVER).Status -ne 'Running') { Start-Service MSSQLSERVER }

# Only the appliance subnet may reach SQL Server from the network.
if (-not (Get-NetFirewallRule -Name 'Contoso-SQL-1433' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'Contoso-SQL-1433' -DisplayName 'SQL Server 1433 (Catalyst appliance)' -Direction Inbound `
        -Protocol TCP -LocalPort 1433 -RemoteAddress $ApplianceSubnet -Action Allow | Out-Null
    Write-Output 'DONE  SQL 1433 firewall rule for the appliance'
}
else {
    Set-NetFirewallRule -Name 'Contoso-SQL-1433' -NewDisplayName 'SQL Server 1433 (Catalyst appliance)'
    Write-Output 'OK    SQL 1433 firewall rule'
}

Write-Output ("INFO  Version: " + (Get-Item 'C:\Program Files\Microsoft SQL Server\MSSQL12.MSSQLSERVER\MSSQL\Binn\sqlservr.exe').VersionInfo.ProductVersion)
