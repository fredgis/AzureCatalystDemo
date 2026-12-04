# Runs on CONTOSO-SQL14 (Run Command), read-only: what the Catalyst appliance does with this server.
#   - Its configuration manager (https://<appliance>:44368, NTLM, local administrator): targets and settings.
#   - This server: the appliance sign-ins (WinRM) and their failures, WinRM errors, and the settings that
#     remote discovery with a local account needs.
# The appliance has no Azure guest agent (it turns it off by design), so it is reached from here.
param(
    [Parameter(Mandatory)][string]$ApplianceIp,
    [Parameter(Mandatory)][string]$AdminUser,
    [Parameter(Mandatory)][string]$AdminPassword,
    [string]$ScanUser = 'catalystscan',
    [int]$Hours = 8
)
$ErrorActionPreference = 'Continue'
$dir = Join-Path $env:ProgramData 'ContosoCatalyst'
New-Item -ItemType Directory -Force $dir | Out-Null
$jar = Join-Path $dir 'diagnose-cookies.txt'
$base = "https://${ApplianceIp}:44368"

function Get-Appliance([string]$Path) {
    $out = Join-Path $dir 'diagnose-response.txt'
    $code = & curl.exe -sk --ntlm -u "${AdminUser}:${AdminPassword}" -b $jar -c $jar --max-time 120 -o $out -w '%{http_code}' "$base$Path"
    $text = if (Test-Path -LiteralPath $out) { Get-Content -Raw -LiteralPath $out } else { '' }
    Remove-Item -LiteralPath $out -ErrorAction SilentlyContinue
    if ($Path -eq '/Home/GetSettings') {
        # Only what drives the guest discovery: software inventory, dependencies, SQL, web apps, and their timings.
        $text = ([regex]::Matches($text, '"[^"]*(?i:guest|inventor|software|depend|deep|appdisc|application|interval|frequency|sql|webapp|disabled|enabled)[^"]*"\s*:\s*("[^"]*"|true|false|\d+|null)') | ForEach-Object { $_.Value }) -join "`n"
    }
    if ($text.Length -gt 6000) { $text = $text.Substring(0, 6000) + '...' }
    Write-Output "APPLIANCE GET $Path -> HTTP $code"
    Write-Output $text
}

Get-Appliance '/' | Select-Object -First 1
Get-Appliance '/Home/GetAllTargets'
Get-Appliance '/Home/GetSettings'
Remove-Item -LiteralPath $jar -ErrorAction SilentlyContinue

$since = (Get-Date).AddHours(-$Hours)
Write-Output "SERVER now $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') (local time), looking back $Hours hours"
$ok = @(Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4624; StartTime = $since } -ErrorAction SilentlyContinue |
        Where-Object { $_.Properties[5].Value -eq $ScanUser })
Write-Output "SIGN-INS of $ScanUser : $($ok.Count)"
$ok | Select-Object -First 5 | ForEach-Object { Write-Output ("  {0:yyyy-MM-dd HH:mm:ss} type {1} from {2}" -f $_.TimeCreated, $_.Properties[8].Value, $_.Properties[18].Value) }
$ko = @(Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4625; StartTime = $since } -ErrorAction SilentlyContinue)
Write-Output "FAILED SIGN-INS (all accounts): $($ko.Count)"
$ko | Select-Object -First 5 | ForEach-Object { Write-Output ("  {0:yyyy-MM-dd HH:mm:ss} {1} from {2} status {3}" -f $_.TimeCreated, $_.Properties[5].Value, $_.Properties[19].Value, $_.Properties[7].Value) }
$winrm = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-WinRM/Operational'; Level = 2; StartTime = $since } -ErrorAction SilentlyContinue)
Write-Output "WINRM ERRORS: $($winrm.Count)"
$winrm | Select-Object -First 3 | ForEach-Object { Write-Output ("  {0:yyyy-MM-dd HH:mm:ss} {1}" -f $_.TimeCreated, ($_.Message -replace '\s+', ' ').Substring(0, [Math]::Min(220, ($_.Message -replace '\s+', ' ').Length))) }
$ps = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-PowerShell/Operational'; StartTime = $since } -ErrorAction SilentlyContinue |
        Where-Object { $_.Id -in 40961, 40962, 53504 })
Write-Output "REMOTE POWERSHELL SESSIONS (provider start events): $($ps.Count), last $(if ($ps) { $ps[0].TimeCreated.ToString('HH:mm:ss') })"
$filter = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name LocalAccountTokenFilterPolicy -ErrorAction SilentlyContinue).LocalAccountTokenFilterPolicy
Write-Output "LocalAccountTokenFilterPolicy: $filter"
Write-Output "Administrators: $((Get-LocalGroupMember -Group Administrators -ErrorAction SilentlyContinue | ForEach-Object { $_.Name }) -join ', ')"
Write-Output "WinRM listeners: $((Get-ChildItem WSMan:\localhost\Listener -ErrorAction SilentlyContinue | ForEach-Object { ($_.Keys -join ';') }) -join ' | ')"
