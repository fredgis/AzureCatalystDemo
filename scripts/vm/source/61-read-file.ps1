# Runs inside CONTOSO-SQL14 through a Run Command. Returns one chunk of a text file, compressed and in
# base64, because a Run Command only returns a few kilobytes of output. Call it again with the next
# offset until offset + chunk length reaches total. Prints one JSON line. Read-only.
param(
    [Parameter(Mandatory)][string]$Path,
    [int]$Offset = 0,
    [int]$Length = 3000
)
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Path)) { Write-Output '{"present":false}'; return }
$bytes = [IO.File]::ReadAllBytes($Path)
$buffer = New-Object IO.MemoryStream
$gzip = New-Object IO.Compression.GZipStream($buffer, [IO.Compression.CompressionMode]::Compress)
$gzip.Write($bytes, 0, $bytes.Length); $gzip.Close()
$b64 = [Convert]::ToBase64String($buffer.ToArray())
$chunk = ''
if ($Offset -lt $b64.Length) { $chunk = $b64.Substring($Offset, [Math]::Min($Length, $b64.Length - $Offset)) }
Write-Output ([ordered]@{
        present      = $true
        lastWriteUtc = (Get-Item -LiteralPath $Path).LastWriteTimeUtc.ToString('s') + 'Z'
        total        = $b64.Length
        offset       = $Offset
        chunk        = $chunk
    } | ConvertTo-Json -Compress)
