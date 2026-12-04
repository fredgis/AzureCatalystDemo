#Requires -Version 7.2
# Builds cockpit/public/azure-icons.svg, the sprite used by the architecture diagrams:
#   - Azure architecture icons, from the official pack of the Azure Architecture Center
#     (https://learn.microsoft.com/azure/architecture/icons/). Microsoft permits their use in
#     architecture diagrams, training materials and documentation, which is the use made here.
#   - GitHub and GitHub Copilot marks, from Simple Icons (https://simpleicons.org, CC0).
# The ids inside each icon are prefixed, so several icons can live in one page without their
# gradients clashing. The sprite is committed: run this again only to change the icon set.
param([string]$Pack = 'https://arch-center.azureedge.net/icons/Azure_Public_Service_Icons_V25.zip')
$ErrorActionPreference = 'Stop'

$azure = [ordered]@{
    'az-users'      = 'identity/10230-icon-service-Users.svg'
    'az-signin'     = 'identity/10232-icon-service-App-Registrations.svg'
    'az-identity'   = 'identity/10227-icon-service-Entra-Managed-Identities.svg'
    'az-vm'         = 'compute/10021-icon-service-Virtual-Machine.svg'
    'az-website'    = 'general/10803-icon-service-Folder-Website.svg'
    'az-sqlserver'  = 'databases/10132-icon-service-SQL-Server.svg'
    'az-sqlmi'      = 'databases/10136-icon-service-SQL-Managed-Instance.svg'
    'az-appservice' = 'app services/10035-icon-service-App-Services.svg'
    'az-storage'    = 'storage/10086-icon-service-Storage-Accounts.svg'
    'az-vnet'       = 'networking/10061-icon-service-Virtual-Networks.svg'
    'az-subnet'     = 'networking/02742-icon-service-Subnet.svg'
    'az-pe'         = 'other/02579-icon-service-Private-Endpoints.svg'
    'az-bastion'    = 'networking/02422-icon-service-Bastions.svg'
    'az-peering'    = 'networking/10081-icon-service-Connections.svg'
    'az-migrate'    = 'migrate/10281-icon-service-Azure-Migrate.svg'
    'az-dms'        = 'migration/10133-icon-service-Azure-Database-Migration-Services.svg'
    'az-rg'         = 'general/10007-icon-service-Resource-Groups.svg'
    'az-device'     = 'intune/10332-icon-service-Devices.svg'
}
$simple = [ordered]@{
    'gh-github'  = 'https://cdn.simpleicons.org/github/181717'
    'gh-copilot' = 'https://cdn.simpleicons.org/githubcopilot/000000'
}

function ConvertTo-Symbol([string]$Id, [string]$Svg) {
    $viewBox = [regex]::Match($Svg, '<svg[^>]*viewBox="([^"]+)"').Groups[1].Value
    if (-not $viewBox) {
        $w = [regex]::Match($Svg, '<svg[^>]*\swidth="([\d.]+)').Groups[1].Value
        $h = [regex]::Match($Svg, '<svg[^>]*\sheight="([\d.]+)').Groups[1].Value
        $viewBox = "0 0 $w $h"
    }
    $fill = [regex]::Match($Svg, '<svg[^>]*\sfill="([^"]+)"').Groups[1].Value
    $inner = [regex]::Match($Svg, '<svg[^>]*>(.*)</svg>', 'Singleline').Groups[1].Value
    $inner = [regex]::Replace($inner, '<title>.*?</title>', '', 'Singleline')
    $inner = [regex]::Replace($inner, '\sid="([^"]+)"', " id=""$Id-`$1""")
    $inner = [regex]::Replace($inner, 'url\(#([^)]+)\)', "url(#$Id-`$1)")
    $inner = [regex]::Replace($inner, '(xlink:)?href="#([^"]+)"', "href=""#$Id-`$2""")
    # Single-colour marks follow the --mark variable (light text in a dark diagram), their own colour otherwise.
    if ($fill) { $inner = "<g style=""fill: var(--mark, $fill)"">$inner</g>" }
    "  <symbol id=""$Id"" viewBox=""$viewBox"">$($inner.Trim())</symbol>"
}

$work = Join-Path ([IO.Path]::GetTempPath()) 'azure-icons'
$zip = Join-Path $work (Split-Path $Pack -Leaf)
if (-not (Test-Path $zip)) {
    New-Item -ItemType Directory -Force -Path $work | Out-Null
    Invoke-WebRequest -UseBasicParsing -Uri $Pack -OutFile $zip -TimeoutSec 300
}
$root = Join-Path $work 'pack'
if (-not (Test-Path $root)) { Expand-Archive -LiteralPath $zip -DestinationPath $root -Force }
$icons = Get-ChildItem -LiteralPath $root -Recurse -Directory -Filter 'Icons' | Select-Object -First 1

$symbols = @()
foreach ($id in $azure.Keys) {
    $file = Join-Path $icons.FullName $azure[$id]
    if (-not (Test-Path -LiteralPath $file)) { throw "Icon not found in the pack: $($azure[$id])" }
    $symbols += ConvertTo-Symbol $id (Get-Content -Raw -LiteralPath $file)
}
foreach ($id in $simple.Keys) {
    $symbols += ConvertTo-Symbol $id (Invoke-WebRequest -UseBasicParsing -Uri $simple[$id] -TimeoutSec 60).Content
}

$out = Join-Path $PSScriptRoot '..\public\azure-icons.svg'
@(
    "<!-- Azure architecture icons ($(Split-Path $Pack -Leaf), https://learn.microsoft.com/azure/architecture/icons/, used under the Microsoft icon terms for architecture diagrams) and Simple Icons GitHub marks (CC0). Built by cockpit/tools/build-azure-icons.ps1. -->"
    '<svg xmlns="http://www.w3.org/2000/svg" style="display:none">'
    $symbols
    '</svg>'
) | Set-Content -LiteralPath $out -Encoding utf8
Write-Host "Sprite written: $((Resolve-Path $out).Path) ($($symbols.Count) icons)"
