# Runs inside CONTOSO-SQL14 through a Run Command. Read-only health check for the cockpit:
# SQL Server version, databases and row counts, legacy site health, appliance reachability.
# Prints one JSON line.
param([string]$ApplianceIp = '10.10.2.10')
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$result = [ordered]@{ checkedAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'; sql = $null; databases = @(); site = $null; activity = $null; applianceListening = $false }

try {
    $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=master;Integrated Security=SSPI;Connect Timeout=10'
    $cn.Open()
    $cmd = $cn.CreateCommand()
    $cmd.CommandText = "SELECT CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(64)), CAST(SERVERPROPERTY('Edition') AS nvarchar(128))"
    $r = $cmd.ExecuteReader(); [void]$r.Read()
    $result.sql = [ordered]@{ version = $r.GetString(0); edition = $r.GetString(1) }
    $r.Close()
    $cmd.CommandText = @"
SELECT d.name, d.state_desc,
  CASE d.name WHEN 'ContosoOrders' THEN (SELECT COUNT_BIG(*) FROM ContosoOrders.dbo.Orders)
              WHEN 'ContosoArchive' THEN (SELECT COUNT_BIG(*) FROM ContosoArchive.dbo.ArchivedOrders) END
FROM sys.databases AS d WHERE d.name IN ('ContosoOrders', 'ContosoArchive') ORDER BY d.name
"@
    $r = $cmd.ExecuteReader()
    while ($r.Read()) { $result.databases += [ordered]@{ name = $r.GetString(0); state = $r.GetString(1); rows = $(if ($r.IsDBNull(2)) { $null } else { $r.GetInt64(2) }) } }
    $r.Close(); $cn.Close()
}
catch { $result.sql = [ordered]@{ error = $_.Exception.Message } }

try {
    $h = Invoke-WebRequest -UseBasicParsing -Uri 'http://localhost/Home/Health' -TimeoutSec 60
    $result.site = $h.Content | ConvertFrom-Json
}
catch {
    # The Freeze phase puts app_offline.htm in place: that is planned downtime, not a failure.
    $status = $(if (Test-Path 'C:\inetpub\ContosoOrders\app_offline.htm') { 'maintenance' } else { 'down' })
    $result.site = [ordered]@{ status = $status; error = $_.Exception.Message }
}

$task = Get-ScheduledTask -TaskName 'ContosoOrdersActivity' -ErrorAction SilentlyContinue
if ($task) { $result.activity = "$($task.State)" }

# The appliance configuration manager listens on 44368 once the appliance is installed.
$client = New-Object System.Net.Sockets.TcpClient
try { $result.applianceListening = $client.ConnectAsync($ApplianceIp, 44368).Wait(5000) -and $client.Connected }
catch { $result.applianceListening = $false }
finally { $client.Dispose() }

Write-Output ($result | ConvertTo-Json -Compress -Depth 5)
