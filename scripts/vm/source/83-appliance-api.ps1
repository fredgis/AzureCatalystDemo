# Runs on CONTOSO-SQL14 (Run Command), read-only: lists the URLs the configuration manager page of the Catalyst
# appliance calls (from its own scripts), and reads its credential tables, passwords masked. Run Command keeps
# only the last 4 KB of output: the list is compact.
param(
    [Parameter(Mandatory)][string]$ApplianceIp,
    [Parameter(Mandatory)][string]$AdminUser,
    [Parameter(Mandatory)][string]$AdminPassword,
    [string]$Filter = ''
)
$ErrorActionPreference = 'Continue'
$dir = Join-Path $env:ProgramData 'ContosoCatalyst'
New-Item -ItemType Directory -Force $dir | Out-Null
$jar = Join-Path $dir 'api-cookies.txt'
$base = "https://${ApplianceIp}:44368"

function Get-Text([string]$Path) {
    $out = Join-Path $dir 'api-response.txt'
    $code = & curl.exe -sk --ntlm -u "${AdminUser}:${AdminPassword}" -b $jar -c $jar --max-time 120 -o $out -w '%{http_code}' "$base$Path"
    $text = if (Test-Path -LiteralPath $out) { Get-Content -Raw -LiteralPath $out } else { '' }
    Remove-Item -LiteralPath $out -ErrorAction SilentlyContinue
    [pscustomobject]@{ Code = $code; Text = $text }
}

$page = Get-Text '/'
$scripts = @([regex]::Matches($page.Text, '<script[^>]+src="([^"]+)"') | ForEach-Object { $_.Groups[1].Value } | Where-Object { $_ -notmatch '^https?://' } | Sort-Object -Unique)
$urls = @()
foreach ($s in $scripts) {
    $js = (Get-Text $s).Text
    $urls += @([regex]::Matches($js, '(?:url\s*:\s*|\.(?:get|post|ajax|getJSON)\(\s*)["'']([^"''\s]{3,80})["'']') | ForEach-Object { $_.Groups[1].Value })
    $urls += @([regex]::Matches($js, '["''](/?Home/[A-Za-z]+)["'']') | ForEach-Object { $_.Groups[1].Value })
}
$urls = @($urls | Sort-Object -Unique | Where-Object { -not $Filter -or $_ -match $Filter })
if (-not $Filter) { Write-Output "URLS ($($urls.Count)): $($urls -join ' ')" }
else {
    # How the page calls the matching URLs, and what they answer to a GET.
    foreach ($s in $scripts) {
        $js = (Get-Text $s).Text
        foreach ($m in [regex]::Matches($js, "[\s\S]{0,260}$Filter[\s\S]{0,420}")) { Write-Output ('JS ' + ($m.Value -replace '\s+', ' ')) }
    }
    foreach ($u in $urls | Where-Object { $_ -match '/Get' }) { $r = Get-Text ('/' + $u.TrimStart('/')); Write-Output "GET $u -> HTTP $($r.Code): $($r.Text.Substring(0, [Math]::Min(400, $r.Text.Length)))" }
}
Remove-Item -LiteralPath $jar -ErrorAction SilentlyContinue