# Runs inside CONTOSO-SQL14 through a Run Command. Rehearsal check for step 6, with the default RowCount
# profile of the validate-post-migration-data skill: the same user tables on both sides, and exact row
# counts. Read-only on both sides. Source: Windows authentication; target: a short-lived Microsoft Entra
# token, reached privately over the network peering. Prints one JSON line.
param(
    [Parameter(Mandatory)][string]$MiFqdn,
    [Parameter(Mandatory)][string]$SqlToken,
    [string]$Databases = 'ContosoOrders,ContosoArchive'
)
$ErrorActionPreference = 'Stop'

function Get-RowCounts([System.Data.SqlClient.SqlConnection]$Cn, [string]$Db) {
    $Cn.ChangeDatabase($Db)
    $cmd = $Cn.CreateCommand(); $cmd.CommandTimeout = 300
    $cmd.CommandText = "SELECT s.name, t.name FROM sys.tables AS t JOIN sys.schemas AS s ON s.schema_id = t.schema_id WHERE t.is_ms_shipped = 0 ORDER BY s.name, t.name"
    $r = $cmd.ExecuteReader(); $tables = @()
    while ($r.Read()) { $tables += , @($r.GetString(0), $r.GetString(1)) }
    $r.Close()
    $counts = [ordered]@{}
    foreach ($t in $tables) {
        $cmd.CommandText = "SELECT COUNT_BIG(*) FROM [" + $t[0].Replace(']', ']]') + "].[" + $t[1].Replace(']', ']]') + "]"
        $counts[$t[0] + '.' + $t[1]] = [int64]$cmd.ExecuteScalar()
    }
    return $counts
}

$source = New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=master;Integrated Security=SSPI;Connect Timeout=15'
$target = New-Object System.Data.SqlClient.SqlConnection "Server=tcp:$MiFqdn,1433;Database=master;Encrypt=True;TrustServerCertificate=False;Connect Timeout=30"
$target.AccessToken = $SqlToken
$results = @()
try {
    $source.Open(); $target.Open()
    foreach ($db in $Databases.Split(',')) {
        $src = Get-RowCounts $source $db
        $tgt = Get-RowCounts $target $db
        $tables = @()
        foreach ($name in $src.Keys) {
            $t = $null; if ($tgt.Contains($name)) { $t = $tgt[$name] }
            $tables += [ordered]@{ table = $name; source = $src[$name]; target = $t; match = ($null -ne $t -and $t -eq $src[$name]) }
        }
        $extra = @($tgt.Keys | Where-Object { -not $src.Contains($_) })
        $missing = @($src.Keys | Where-Object { -not $tgt.Contains($_) })
        $ok = ($missing.Count -eq 0 -and $extra.Count -eq 0 -and -not ($tables | Where-Object { -not $_.match }))
        $results += [ordered]@{ database = $db; tablesSource = $src.Count; tablesTarget = $tgt.Count; missingOnTarget = $missing; extraOnTarget = $extra; tables = $tables; result = $(if ($ok) { 'Passed' } else { 'Failed' }) }
    }
}
finally { $source.Close(); $target.Close() }

$overall = 'Passed'
if ($results | Where-Object { $_.result -ne 'Passed' }) { $overall = 'Failed' }
Write-Output ([ordered]@{
        checkedAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
        profile   = 'RowCount'
        source    = 'SQL Server 2014 on the customer server, Windows authentication'
        target    = 'Azure SQL Managed Instance, Microsoft Entra authentication'
        databases = $results
        result    = $overall
    } | ConvertTo-Json -Compress -Depth 6)
