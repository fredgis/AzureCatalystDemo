# Runs inside CONTOSO-SQL14 through a Run Command. Registers a scheduled task that creates a few orders
# every 5 minutes, so the database has real activity (performance data for Catalyst, writes to freeze
# during the cutover). Idempotent.
$ErrorActionPreference = 'Stop'

$dir = 'C:\ContosoOps'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$job = Join-Path $dir 'new-orders.ps1'
$content = @'
$cn = New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=ContosoOrders;Integrated Security=SSPI;Connect Timeout=10'
try {
    $cn.Open()
    $rand = New-Object System.Random
    for ($n = 0; $n -lt $rand.Next(1, 4); $n++) {
        $cmd = $cn.CreateCommand()
        $cmd.CommandText = 'EXEC dbo.usp_CreateOrder @CustomerId = @c, @ProductId = @p, @Quantity = @q'
        [void]$cmd.Parameters.AddWithValue('@c', $rand.Next(1, 201))
        [void]$cmd.Parameters.AddWithValue('@p', $rand.Next(1, 41))
        [void]$cmd.Parameters.AddWithValue('@q', $rand.Next(1, 6))
        [void]$cmd.ExecuteScalar()
    }
}
catch { }
finally { $cn.Close() }
'@
Set-Content -Path $job -Value $content -Encoding UTF8

if (-not (Get-ScheduledTask -TaskName 'ContosoOrdersActivity' -ErrorAction SilentlyContinue)) {
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$job`""
    $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 5)
    Register-ScheduledTask -TaskName 'ContosoOrdersActivity' -Action $action -Trigger $trigger -User 'SYSTEM' -RunLevel Highest `
        -Description 'Contoso Orders: a few new orders every 5 minutes' | Out-Null
    Write-Output 'DONE  Scheduled task ContosoOrdersActivity (every 5 minutes)'
}
else { Write-Output 'OK    Scheduled task ContosoOrdersActivity' }
