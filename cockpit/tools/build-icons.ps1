#Requires -Version 7.2
# Builds cockpit/public/icons.svg, an SVG sprite of the official Fluent UI System Icons
# (https://github.com/microsoft/fluentui-system-icons, MIT license), package @fluentui/svg-icons.
# The sprite is committed, so the cockpit needs no network access on the day of the demo.
# Run it again only to change the icon set: ./cockpit/tools/build-icons.ps1
param([string]$Version = '1.1.347')
$ErrorActionPreference = 'Stop'

# Cockpit name -> Fluent icon name (first one found is used).
$icons = [ordered]@{
    'building'  = @('building_24_regular')
    'cloud'     = @('cloud_24_regular')
    'database'  = @('database_24_regular')
    'server'    = @('server_24_regular')
    'globe'     = @('globe_24_regular')
    'catalyst'  = @('cloud_arrow_up_24_regular')
    'code'      = @('code_24_regular')
    'sparkle'   = @('sparkle_24_regular')
    'appliance' = @('scan_24_regular', 'eye_24_regular')
    'storage'   = @('archive_24_regular', 'box_24_regular')
    'repo'      = @('branch_24_regular', 'branch_fork_24_regular')
    'lock'      = @('lock_closed_24_regular')
    'ok'        = @('checkmark_circle_24_filled')
    'wait'      = @('clock_24_regular')
    'error'     = @('dismiss_circle_24_filled')
    'warning'   = @('warning_24_filled')
    'na'        = @('subtract_circle_24_regular')
    'play'      = @('play_24_regular')
    'reset'     = @('arrow_counterclockwise_24_regular')
    'stop'      = @('stop_24_regular', 'record_stop_24_regular')
    'open'      = @('open_24_regular')
    'shield'    = @('shield_checkmark_24_regular')
    'document'  = @('document_24_regular')
    'refresh'   = @('arrow_sync_24_regular')
    'prepare'   = @('wrench_24_regular')
    'freeze'    = @('snowflake_24_regular', 'weather_snowflake_24_regular')
    'backup'    = @('save_24_regular')
    'restore'   = @('arrow_download_24_regular')
    'switch'    = @('arrow_swap_24_regular')
    'check'     = @('task_list_square_ltr_24_regular', 'checkbox_checked_24_regular')
    'rollback'  = @('arrow_undo_24_regular')
    'signoff'   = @('signature_24_regular', 'person_available_24_regular')
    'arrow'     = @('arrow_right_24_regular')
    'presenter' = @('presenter_24_regular', 'slide_text_24_regular')
    'search'    = @('search_24_regular')
}

$symbols = foreach ($id in $icons.Keys) {
    $svg = $null; $used = $null
    foreach ($name in $icons[$id]) {
        try { $svg = (Invoke-WebRequest -UseBasicParsing -Uri "https://unpkg.com/@fluentui/svg-icons@$Version/icons/$name.svg" -TimeoutSec 30).Content; $used = $name; break }
        catch { }
    }
    if (-not $svg) { throw "No Fluent icon found for '$id' ($($icons[$id] -join ', '))" }
    $viewBox = [regex]::Match($svg, 'viewBox="([^"]+)"').Groups[1].Value
    $inner = [regex]::Match($svg, '<svg[^>]*>(.*)</svg>', 'Singleline').Groups[1].Value.Trim()
    Write-Host "  $id <- $used"
    "  <symbol id=""i-$id"" viewBox=""$viewBox""><!-- $used -->$inner</symbol>"
}

$out = Join-Path $PSScriptRoot '..\public\icons.svg'
@(
    "<!-- Fluent UI System Icons $Version (MIT), https://github.com/microsoft/fluentui-system-icons. Built by cockpit/tools/build-icons.ps1. -->"
    '<svg xmlns="http://www.w3.org/2000/svg" style="display:none">'
    $symbols
    '</svg>'
) | Set-Content -LiteralPath $out -Encoding utf8
Write-Host "Sprite written: $((Resolve-Path $out).Path) ($($icons.Count) icons)"
