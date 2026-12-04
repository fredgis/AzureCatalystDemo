# Runs inside CONTOSO-SQL14 through a Run Command. Connectivity evidence for the migration prerequisites,
# taken from the customer network: name resolution of SQL MI and of the storage private endpoint, TCP 1433
# to SQL MI, a Microsoft Entra connection to SQL MI, and SQL MI reading a backup in the private storage with
# its managed identity (the path the restore uses). Read-only on the data; on SQL MI it only adds the
# managed-identity credential for the backup container. Prints one JSON line.
param(
    [Parameter(Mandatory)][string]$MiFqdn,
    [Parameter(Mandatory)][string]$StorageAccount,
    [Parameter(Mandatory)][string]$BackupBlob,
    [Parameter(Mandatory)][string]$SqlToken
)
$ErrorActionPreference = 'Stop'
$result = [ordered]@{ testedAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'; from = 'customer server (on-premises network)' }

function Get-Resolution([string]$Name) {
    try { (Resolve-DnsName -Name $Name -Type A -ErrorAction Stop | Where-Object { $_.Type -eq 'A' } | Select-Object -ExpandProperty IPAddress) -join ',' }
    catch { "error: $($_.Exception.Message)" }
}
# Source side: rights of the migration account, sizes and change rate (baseline for the outage window).
$src = New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=master;Integrated Security=SSPI;Connect Timeout=15'
$src.Open()
try {
    $q = $src.CreateCommand()
    $q.CommandText = @"
SELECT IS_SRVROLEMEMBER('sysadmin'),
  (SELECT CAST(SUM(size) * 8 / 1024.0 AS decimal(10,1)) FROM sys.master_files WHERE database_id = DB_ID('ContosoOrders')),
  (SELECT CAST(SUM(size) * 8 / 1024.0 AS decimal(10,1)) FROM sys.master_files WHERE database_id = DB_ID('ContosoArchive')),
  (SELECT COUNT(*) FROM ContosoOrders.dbo.Orders WHERE OrderDate >= DATEADD(hour, -24, SYSDATETIME())),
  STUFF((SELECT ',' + name FROM sys.databases WHERE database_id > 4 ORDER BY name FOR XML PATH('')), 1, 1, ''),
  (SELECT COUNT(*) FROM sys.databases WHERE database_id > 4 AND is_encrypted = 1)
"@
    $r = $q.ExecuteReader(); [void]$r.Read()
    $result.source = [ordered]@{ migrationAccountIsSysadmin = ($r.GetInt32(0) -eq 1); contosoOrdersMb = $r.GetDecimal(1); contosoArchiveMb = $r.GetDecimal(2); ordersLast24h = $r.GetInt32(3)
        userDatabases = $r.GetString(4); encryptedDatabases = $r.GetInt32(5) }
    $r.Close()
}
finally { $src.Close() }

$blobHost = "$StorageAccount.blob.core.windows.net"
$result.dns = [ordered]@{ sqlMi = Get-Resolution $MiFqdn; storage = Get-Resolution $blobHost }
$result.tcp1433 = (Test-NetConnection -ComputerName $MiFqdn -Port 1433 -WarningAction SilentlyContinue).TcpTestSucceeded

$cn = New-Object System.Data.SqlClient.SqlConnection "Server=tcp:$MiFqdn,1433;Database=master;Encrypt=True;TrustServerCertificate=False;Connect Timeout=30"
$cn.AccessToken = $SqlToken
try {
    $cn.Open()
    $cmd = $cn.CreateCommand(); $cmd.CommandTimeout = 300
    $cmd.CommandText = "SELECT CAST(SERVERPROPERTY('EngineEdition') AS int), CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(64)), SUSER_SNAME()"
    $r = $cmd.ExecuteReader(); [void]$r.Read()
    $result.entraConnection = [ordered]@{ ok = $true; engineEdition = $r.GetInt32(0); version = $r.GetString(1) }
    $r.Close()

    # The instance reads the backup with its own identity, through the storage private endpoint.
    $container = "https://$blobHost/" + $BackupBlob.Split('/')[0]
    $cmd.CommandText = "IF NOT EXISTS (SELECT 1 FROM sys.credentials WHERE name = N'$container') CREATE CREDENTIAL [$container] WITH IDENTITY = 'MANAGED IDENTITY'"
    [void]$cmd.ExecuteNonQuery()
    $cmd.CommandText = "RESTORE HEADERONLY FROM URL = N'https://$blobHost/$BackupBlob'"
    $table = New-Object System.Data.DataTable
    $table.Load($cmd.ExecuteReader())
    $row = $table.Rows[0]
    $result.miReadsBackup = [ordered]@{
        ok           = $true
        backupSets   = $table.Rows.Count
        databaseName = "$($row.DatabaseName)"
        hasChecksums = [bool]$row.HasBackupChecksums
        encrypted    = -not ($row.IsNull('KeyAlgorithm') -or "$($row.KeyAlgorithm)" -eq '')
    }
}
catch {
    if (-not $result.Contains('entraConnection')) { $result.entraConnection = [ordered]@{ ok = $false; error = $_.Exception.Message } }
    else { $result.miReadsBackup = [ordered]@{ ok = $false; error = $_.Exception.Message } }
}
finally { $cn.Close() }

Write-Output ($result | ConvertTo-Json -Compress -Depth 5)
