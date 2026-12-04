# Runs inside CONTOSO-SQL14 through a Run Command. Final backups for the offline migration:
#   1. optional freeze: the website shows a maintenance page and the background activity stops;
#   2. full backup of each database WITH CHECKSUM, then RESTORE VERIFYONLY WITH CHECKSUM;
#   3. upload to the private storage, one folder per database (what DMS and the Log Replay Service expect),
#      after removing the previous backups of that folder.
# The storage is reached through its private endpoint, with a short-lived Microsoft Entra token given by
# the presenter. Prints one JSON line with the evidence (file, size, SHA-256, LSNs, checksum).
param(
    [Parameter(Mandatory)][string]$StorageAccount,
    [Parameter(Mandatory)][string]$StorageToken,
    [string]$Container = 'backups',
    [string]$Databases = 'ContosoOrders,ContosoArchive',
    [string]$Freeze = 'false'
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$siteRoot = 'C:\inetpub\ContosoOrders'
$evidence = [ordered]@{ takenAt = $null; frozen = $false; databases = @() }

if ($Freeze -eq 'true') {
    Set-Content -Path (Join-Path $siteRoot 'app_offline.htm') -Encoding ASCII -Value @'
<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Contoso Orders - maintenance</title></head>
<body style="font-family:Segoe UI,sans-serif;margin:60px"><h1>Contoso Orders is moving to Azure</h1>
<p>The application is in a planned maintenance window. It will be back shortly.</p></body></html>
'@
    Disable-ScheduledTask -TaskName 'ContosoOrdersActivity' | Out-Null
    $evidence.frozen = $true
}

function Invoke-Sql([string]$Sql) {
    $cn = New-Object System.Data.SqlClient.SqlConnection 'Server=localhost;Database=master;Integrated Security=SSPI;Connect Timeout=15'
    $cn.Open()
    try {
        $cmd = $cn.CreateCommand(); $cmd.CommandTimeout = 1800; $cmd.CommandText = $Sql
        $table = New-Object System.Data.DataTable
        $table.Load($cmd.ExecuteReader())
        return , $table
    }
    finally { $cn.Close() }
}

function Invoke-Blob([string]$Method, [string]$Url, [string]$InFile) {
    $headers = @{ Authorization = "Bearer $StorageToken"; 'x-ms-version' = '2023-11-03' }
    if ($InFile) {
        $headers['x-ms-blob-type'] = 'BlockBlob'
        return Invoke-WebRequest -UseBasicParsing -Method $Method -Uri $Url -Headers $headers -InFile $InFile -ContentType 'application/octet-stream'
    }
    return Invoke-WebRequest -UseBasicParsing -Method $Method -Uri $Url -Headers $headers
}

$base = "https://$StorageAccount.blob.core.windows.net/$Container"
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss')
$evidence.takenAt = (Get-Date).ToUniversalTime().ToString('s') + 'Z'

foreach ($db in $Databases.Split(',')) {
    $dir = Join-Path 'C:\Backups' $db
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $file = Join-Path $dir ("{0}_full_{1}.bak" -f $db, $stamp)

    Invoke-Sql ("BACKUP DATABASE [{0}] TO DISK = N'{1}' WITH CHECKSUM, INIT, FORMAT, NAME = N'{0} full {2}'" -f $db, $file, $stamp) | Out-Null
    Invoke-Sql ("RESTORE VERIFYONLY FROM DISK = N'{0}' WITH CHECKSUM" -f $file) | Out-Null
    $header = (Invoke-Sql ("RESTORE HEADERONLY FROM DISK = N'{0}'" -f $file)).Rows[0]

    # One folder per database, holding only this backup.
    $list = Invoke-Blob 'GET' ($base + "?restype=container&comp=list&prefix=$db/")
    $xml = [xml]("$($list.Content)".TrimStart([char]0xFEFF))
    foreach ($name in $xml.EnumerationResults.Blobs.Blob | ForEach-Object { $_.Name }) {
        if ($name) { Invoke-Blob 'DELETE' "$base/$name" | Out-Null }
    }
    $blobName = "$db/" + (Split-Path $file -Leaf)
    Invoke-Blob 'PUT' "$base/$blobName" $file | Out-Null

    $sha = [Security.Cryptography.SHA256]::Create()
    $stream = [IO.File]::OpenRead($file)
    try { $hash = -join ($sha.ComputeHash($stream) | ForEach-Object { $_.ToString('x2') }) } finally { $stream.Dispose() }

    $evidence.databases += [ordered]@{
        name             = $db
        file             = Split-Path $file -Leaf
        blob             = "$Container/$blobName"
        bytes            = (Get-Item $file).Length
        sha256           = $hash
        firstLsn         = "$($header.FirstLSN)"
        lastLsn          = "$($header.LastLSN)"
        backupFinishDate = ([datetime]$header.BackupFinishDate).ToUniversalTime().ToString('s') + 'Z'
        hasChecksums     = [bool]$header.HasBackupChecksums
        verified         = $true
    }
}

Write-Output ($evidence | ConvertTo-Json -Compress -Depth 5)
