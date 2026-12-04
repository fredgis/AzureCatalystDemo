# Runs inside CONTOSO-SQL14 through a Run Command. Starts the planned downtime of the offline migration:
# the website shows a maintenance page and the background activity stops, so the databases no longer
# change. Prints one JSON line with the evidence (remaining user sessions on the databases). Idempotent.
$ErrorActionPreference = 'Stop'

$offline = 'C:\inetpub\ContosoOrders\app_offline.htm'
if (-not (Test-Path $offline)) {
    Set-Content -Path $offline -Encoding ASCII -Value @'
<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Contoso Orders - maintenance</title></head>
<body style="font-family:Segoe UI,sans-serif;margin:60px"><h1>Contoso Orders is moving to Azure</h1>
<p>The application is in a planned maintenance window. It will be back shortly.</p></body></html>
'@
}
$task = Get-ScheduledTask -TaskName 'ContosoOrdersActivity' -ErrorAction SilentlyContinue
if ($task -and $task.State -ne 'Disabled') { Disable-ScheduledTask -TaskName 'ContosoOrdersActivity' | Out-Null }

# Wait for the website worker to release its connections (app_offline.htm unloads the application).
$sessions = -1
for ($i = 0; $i -lt 12; $i++) {
    $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=master;Integrated Security=SSPI;Connect Timeout=10'
    $cn.Open()
    try {
        $cmd = $cn.CreateCommand()
        $cmd.CommandText = "SELECT COUNT(*) FROM sys.dm_exec_sessions WHERE is_user_process = 1 AND session_id <> @@SPID AND database_id IN (DB_ID('ContosoOrders'), DB_ID('ContosoArchive'))"
        $sessions = [int]$cmd.ExecuteScalar()
    }
    finally { $cn.Close() }
    if ($sessions -eq 0) { break }
    Start-Sleep -Seconds 5
}

Write-Output ([ordered]@{
        frozenAt          = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
        maintenancePage   = (Test-Path $offline)
        activityTask      = "$((Get-ScheduledTask -TaskName 'ContosoOrdersActivity' -ErrorAction SilentlyContinue).State)"
        userSessionsOnDbs = $sessions
    } | ConvertTo-Json -Compress)
