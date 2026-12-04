# Runs inside CONTOSO-SQL14 through a Run Command. Ends the freeze: the website serves requests again and
# the background activity restarts. Used by Reset and for a rollback. Idempotent.
# Ends with one JSON line: the website health once back, the rollback evidence.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$offline = 'C:\inetpub\ContosoOrders\app_offline.htm'
if (Test-Path $offline) { Remove-Item $offline -Force; Write-Output 'DONE  Website back online' }
else { Write-Output 'OK    Website online' }

$task = Get-ScheduledTask -TaskName 'ContosoOrdersActivity' -ErrorAction SilentlyContinue
if ($task -and $task.State -eq 'Disabled') { Enable-ScheduledTask -TaskName 'ContosoOrdersActivity' | Out-Null; Write-Output 'DONE  Background activity restarted' }
elseif ($task) { Write-Output 'OK    Background activity running' }

# The first request after the maintenance page starts the application again: allow it some time.
$health = $null
for ($i = 0; $i -lt 6 -and -not $health; $i++) {
    try { $health = (Invoke-WebRequest -UseBasicParsing -Uri 'http://localhost/Home/Health' -TimeoutSec 60).Content | ConvertFrom-Json }
    catch { Start-Sleep -Seconds 10 }
}
$state = $null
$task = Get-ScheduledTask -TaskName 'ContosoOrdersActivity' -ErrorAction SilentlyContinue
if ($task) { $state = "$($task.State)" }
$site = [ordered]@{ status = 'down'; dbEngine = $null }
if ($health) { $site = [ordered]@{ status = $health.status; dbEngine = $health.dbEngine } }
Write-Output ([ordered]@{ checkedAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'; website = $site; activity = $state } | ConvertTo-Json -Compress)
