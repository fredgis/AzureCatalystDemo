# Runs on CONTOSO-SQL14 (Run Command), read-only: lists the calls the configuration manager page of the Catalyst
# appliance makes for credentials and discovery, from its own scripts, and reads the credential tables.
param(
    [Parameter(Mandatory)][string]$ApplianceIp,
    [Parameter(Mandatory)][string]$AdminUser,
    [Parameter(Mandatory)][string]$AdminPassword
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
Write-Output "PAGE scripts: $($scripts -join ', ')"
$calls = @()
foreach ($s in $scripts) {
    $js = (Get-Text $s).Text
    $calls += @([regex]::Matches($js, '["''](/?(?:Home|Credentials|SmartCredentials|TargetServerValidation|Discovery)[A-Za-z]*/[A-Za-z]+)["'']') | ForEach-Object { $_.Groups[1].Value })
    foreach ($m in [regex]::Matches($js, '.{0,160}(?i:SoftwareInventory|DeepDiscovery|SmartCredential).{0,160}')) {
        $calls += 'CONTEXT ' + ($m.Value -replace '\s+', ' ')
    }
}
$calls | Sort-Object -Unique | Select-Object -First 120 | ForEach-Object { Write-Output $_ }
foreach ($p in '/Home/GetAllSmartCredentials', '/Home/GetSmartCredentials', '/SmartCredentials', '/Credentials', '/Home/GetAllCredentials') {
    $r = Get-Text $p
    $t = $r.Text -replace '(?i)("(password|secret|key)[^"]*"\s*:\s*)"[^"]*"', '$1"***"'; if ($t.Length -gt 1500) { $t = $t.Substring(0, 1500) + '...' }
    Write-Output "GET $p -> HTTP $($r.Code): $t"
}
Remove-Item -LiteralPath $jar -ErrorAction SilentlyContinue
