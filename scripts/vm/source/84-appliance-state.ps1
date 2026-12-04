# Runs on CONTOSO-SQL14 (Run Command), read-only: the state of the guest discovery on the Catalyst appliance
# (mapping mode, apps and roles mapping, targets known by the service), passwords masked, 4 KB of output at most.
param(
    [Parameter(Mandatory)][string]$ApplianceIp,
    [Parameter(Mandatory)][string]$AdminUser,
    [Parameter(Mandatory)][string]$AdminPassword
)
$ErrorActionPreference = 'Continue'
$dir = Join-Path $env:ProgramData 'ContosoCatalyst'
New-Item -ItemType Directory -Force $dir | Out-Null
$jar = Join-Path $dir 'state-cookies.txt'
$base = "https://${ApplianceIp}:44368"
foreach ($p in '/Home/GetSmartCredentialToggle', '/Home/GetIsManualFeatureEnabled', '/Home/GetAllAppsAndRoles', '/Home/GetTargetsFromService', '/Home/GetApplianceServices') {
    $out = Join-Path $dir 'state-response.txt'
    $code = & curl.exe -sk --ntlm -u "${AdminUser}:${AdminPassword}" -b $jar -c $jar --max-time 180 -o $out -w '%{http_code}' "$base$p"
    $text = if (Test-Path -LiteralPath $out) { Get-Content -Raw -LiteralPath $out } else { '' }
    Remove-Item -LiteralPath $out -ErrorAction SilentlyContinue
    $text = $text -replace '(?i)("password"\s*:\s*)"[^"]*"', '$1"***"'
    if ($text.Length -gt 700) { $text = $text.Substring(0, 700) + '...' }
    Write-Output "GET $p -> $code $text"
}
Remove-Item -LiteralPath $jar -ErrorAction SilentlyContinue