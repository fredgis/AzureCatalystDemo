#Requires -Version 7.2
<#
.SYNOPSIS
    Copies a demo password to the clipboard, without showing it.

.EXAMPLE
    ./scripts/secret.ps1                       # lists the available names
    ./scripts/secret.ps1 vm-admin-password     # copies the VM password (Bastion)
#>
param([string]$Name)

. (Join-Path $PSScriptRoot 'lib\common.ps1')

$file = Join-Path (Get-StateDir) 'secrets.json'
$names = if (Test-Path -LiteralPath $file) { @((Get-Content -Raw -LiteralPath $file | ConvertFrom-Json).PSObject.Properties.Name) } else { @() }

if (-not $Name) {
    Write-Step 'Demo passwords (encrypted on this PC)'
    $names | ForEach-Object { Write-Host "  $_" }
    return
}
if ($names -notcontains $Name) { throw "Unknown password: $Name. Available names: $($names -join ', ')" }

Set-Clipboard -Value (Get-DemoSecret $Name)
Write-Ok "$Name copied to the clipboard"
