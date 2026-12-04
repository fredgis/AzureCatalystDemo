# Runs inside CONTOSO-SQL14 through a Run Command. Ends the freeze: the website serves requests again and
# the background activity restarts. Used by Reset and for a rollback. Idempotent.
$ErrorActionPreference = 'Stop'

$offline = 'C:\inetpub\ContosoOrders\app_offline.htm'
if (Test-Path $offline) { Remove-Item $offline -Force; Write-Output 'DONE  Website back online' }
else { Write-Output 'OK    Website online' }

$task = Get-ScheduledTask -TaskName 'ContosoOrdersActivity' -ErrorAction SilentlyContinue
if ($task -and $task.State -eq 'Disabled') { Enable-ScheduledTask -TaskName 'ContosoOrdersActivity' | Out-Null; Write-Output 'DONE  Background activity restarted' }
elseif ($task) { Write-Output 'OK    Background activity running' }
