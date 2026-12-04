# Runs on the customer server (CONTOSO-SQL14): drives the Azure Catalyst appliance configuration manager
# (https://<appliance>:44368) through the same calls as its web page, so the appliance is registered and
# starts discovery without Bastion and without the portal. Windows authentication (NTLM) with the local
# administrator of the appliance; one cookie jar on disk keeps the same session across Run Command calls
# (the device-code sign-in lives in that session).
#
# Step 'start'   : saves the project key and starts the device-code sign-in; prints the code to enter.
# Step 'finish'  : waits for the sign-in, registers the appliance, adds the Windows and SQL credentials and
#                  the customer server, validates it and starts discovery. Progress goes to a log file.
# Step 'inventory': adds (or updates) the Windows credential of the guest discovery: software inventory first,
#                  then SQL Server, web apps and dependencies. The discovery credential alone discovers the
#                  server; without this one the appliance never looks inside it. No Azure sign-in needed.
# Step 'status'  : prints the log, the targets and the credentials (passwords masked).
# Idempotent: a registered appliance skips registration; existing credentials and targets are updated.
param(
    [Parameter(Mandatory)][ValidateSet('start', 'finish', 'inventory', 'status')][string]$Step,
    [string]$ApplianceIp,
    [string]$AdminUser,
    [string]$AdminPassword,
    [string]$ProjectKey,
    # 'false' when the appliance is already registered: only the credentials, the server and discovery are redone.
    [string]$Register = 'true',
    [string]$ServerIp,
    [string]$WindowsUser,
    [string]$WindowsPassword,
    [string]$SqlUser,
    [string]$SqlPassword
)
$ErrorActionPreference = 'Stop'
$dir = Join-Path $env:ProgramData 'ContosoCatalyst'
New-Item -ItemType Directory -Force $dir | Out-Null
$jar = Join-Path $dir 'appliance-cookies.txt'
$log = Join-Path $dir 'appliance-register.log'
$base = "https://${ApplianceIp}:44368"

function Write-Log([string]$Message) {
    $line = "{0:HH:mm:ss}  {1}" -f (Get-Date), $Message
    Add-Content -LiteralPath $log -Value $line
    Write-Output $line
}

# curl.exe: Windows PowerShell 5.1 cannot complete TLS with the configuration manager, curl (Schannel) can.
function Invoke-Appliance([string]$Method, [string]$Path, $Body, [int]$TimeoutSeconds = 120) {
    $out = Join-Path $dir 'response.json'
    $args = @('-sk', '--ntlm', '-u', "${AdminUser}:${AdminPassword}", '-b', $jar, '-c', $jar, '--max-time', "$TimeoutSeconds",
        '-o', $out, '-w', '%{http_code}', '-X', $Method)
    if ($script:Token) { $args += @('-H', "__RequestVerificationToken: $($script:Token)") }
    if ($null -ne $Body) {
        $bodyFile = Join-Path $dir 'request.json'
        [IO.File]::WriteAllText($bodyFile, ($Body | ConvertTo-Json -Depth 8 -Compress), [Text.UTF8Encoding]::new($false))
        $args += @('-H', 'Content-Type: application/json', '--data-binary', "@$bodyFile")
    }
    $code = & curl.exe @args "$base$Path"
    if ($bodyFile) { Remove-Item -LiteralPath $bodyFile -ErrorAction SilentlyContinue }
    $text = if (Test-Path -LiteralPath $out) { Get-Content -Raw -LiteralPath $out } else { '' }
    Remove-Item -LiteralPath $out -ErrorAction SilentlyContinue
    $json = $null
    try { $json = $text | ConvertFrom-Json } catch { }
    [pscustomobject]@{ Code = [int]$code; Text = $text; Json = $json }
}

# Anti-forgery token: hidden field of the home page, bound to the session cookie and the Windows user.
function Open-Session {
    $r = Invoke-Appliance 'GET' '/' $null 180
    if ($r.Code -ne 200) { throw "Configuration manager: HTTP $($r.Code) on the home page" }
    $script:Token = [regex]::Match($r.Text, '__RequestVerificationToken"[^>]*value="([^"]+)"').Groups[1].Value
    if (-not $script:Token) { throw 'Configuration manager: no anti-forgery token on the home page' }
}

# Long operations hold a lock on the appliance: the call answers {lockBlock:true} and is retried.
function Invoke-Step([string]$Method, [string]$Path, $Body, [int]$TimeoutSeconds = 120, [int]$Tries = 20) {
    for ($i = 1; $i -le $Tries; $i++) {
        $r = Invoke-Appliance $Method $Path $Body $TimeoutSeconds
        if ($r.Json -and $r.Json.PSObject.Properties['lockBlock'] -and $r.Json.lockBlock) { Start-Sleep -Seconds 15; continue }
        return $r
    }
    throw "$Path stays locked by another operation"
}

function Get-Short($r) {
    $text = $r.Text -replace '(?i)("password"\s*:\s*)"[^"]*"', '$1"***"'
    if ($text.Length -gt 400) { $text.Substring(0, 400) + '...' } else { $text }
}

# The credential of the guest discovery (software inventory, then SQL Server, web apps, dependencies), and the
# switch of the page "Disable the slider if you don't want to perform these features": its mapping mode must be
# Automatic, so the appliance tries the credentials on the servers itself. In Manual mode it waits for each server
# to be mapped by hand ("Apps and roles"), and the guest discovery never starts.
# Values (Appliance.CredentialMappingType of the page): 0 Disabled, 1 Hybrid, 2 Manual, 3 Automatic.
function Add-InventoryCredential {
    $r = Invoke-Step 'POST' '/Home/AddOrUpdateSmartCredential' @{ credentials = @{ friendlyName = 'contosoinventory'; username = $WindowsUser; password = $WindowsPassword; targetType = 'Windows (Non-domain)'; domain = ''; status = 0 } }
    Write-Log "Software inventory credential: HTTP $($r.Code) $(Get-Short $r)"
    if (-not ($r.Json -and $r.Json.success)) { throw "The software inventory credential was not saved: $(Get-Short $r)" }
    $mode = (Invoke-Step 'GET' '/Home/GetSmartCredentialToggle' $null).Json.credentialMappingType
    if ("$mode" -ne '3') {
        $set = Invoke-Step 'POST' '/Home/SetSmartCredentialToggle' @{ credentialMappingType = '3' } 600
        Write-Log "Guest discovery mode $mode -> Automatic: HTTP $($set.Code) $(Get-Short $set)"
        $mode = (Invoke-Step 'GET' '/Home/GetSmartCredentialToggle' $null).Json.credentialMappingType
        if ("$mode" -ne '3') { throw "The guest discovery mode is still $mode, not Automatic (3): $(Get-Short $set)" }
    }
    Write-Log 'Guest discovery mode: Automatic'
}

switch ($Step) {
    'start' {
        Remove-Item -LiteralPath $jar, $log -ErrorAction SilentlyContinue
        Open-Session
        $login = Invoke-Step 'GET' '/Home/CheckIfLoginRequired' $null
        Write-Log "Login required: $(Get-Short $login)"
        $save = Invoke-Step 'POST' '/Home/SaveConfigString' @{ configString = $ProjectKey }
        Write-Log "Key: HTTP $($save.Code) $(Get-Short $save)"
        if (-not ($save.Json -and $save.Json.success)) { throw "The appliance refused the project key: $(Get-Short $save)" }
        $code = Invoke-Step 'GET' '/Home/GetUserCode' $null 180
        Write-Log "Sign-in: HTTP $($code.Code) $(Get-Short $code)"
        if (-not $code.Json) { throw "No device code: $(Get-Short $code)" }
        Write-Output "DEVICECODE $($code.Json.UserCode) $($code.Json.VerificationUrl) loginRequired=$($code.Json.IsLoginRequired)"
    }
    'finish' {
        Open-Session
        for ($i = 1; $i -le 4; $i++) {
            $auth = Invoke-Step 'GET' '/Home/GetAzureAuthResponse' $null 330
            Write-Log "Sign-in result: $(Get-Short $auth)"
            if ($auth.Json -and $auth.Json.success) { break }
        }
        if (-not ($auth.Json -and $auth.Json.success)) { throw 'The device-code sign-in did not complete.' }

        if ($Register -eq 'true') {
            $reg = Invoke-Step 'POST' '/Home/SetConfigurationAsync' @{ configString = $ProjectKey } 1800
            Write-Log "Registration: HTTP $($reg.Code) $(Get-Short $reg)"
            if (-not ($reg.Json -and $reg.Json.success)) { throw "Registration failed: $(Get-Short $reg)" }
            foreach ($artifact in 'PutSQLSpecificArtifacts', 'PutWebAppSpecificArtifacts') {
                $a = Invoke-Step 'GET' "/Home/$artifact" $null 900
                Write-Log "${artifact}: $(Get-Short $a)"
            }
        }
        else { Write-Log 'Already registered: registration skipped' }

        $win = Invoke-Step 'POST' '/Home/AddOrUpdateCredential' @{ credentials = @{ friendlyName = 'contosowindows'; username = $WindowsUser; password = $WindowsPassword; targetType = 'Windows Server' } }
        Write-Log "Windows credential: $(Get-Short $win)"
        $sql = Invoke-Step 'POST' '/Home/AddOrUpdateSmartCredential' @{ credentials = @{ friendlyName = 'contososql'; username = $SqlUser; password = $SqlPassword; targetType = 'SQL Server Authentication'; domain = ''; status = 0 } }
        Write-Log "SQL credential: $(Get-Short $sql)"
        Add-InventoryCredential
        $conn = Invoke-Step 'POST' '/Home/SaveSQLConnectionSettings' @{ EncryptConnection = $false; TrustServerCertificate = $true }
        Write-Log "SQL connection settings: $(Get-Short $conn)"

        $id = [guid]::NewGuid().ToString()
        $add = Invoke-Step 'POST' '/Home/AddTargets' @{ targets = @(@{ id = $id; friendlyName = 'contosowindows'; IPAddress = $ServerIp; port = '5985'; type = 'Windows Server'; status = '8' }) }
        Write-Log "Server ${ServerIp}: $(Get-Short $add)"
        $val = Invoke-Step 'POST' '/Home/ValidateTargets' @{ ids = @($id) } 600
        Write-Log "Validation: $(Get-Short $val)"
        $ids = (Invoke-Step 'GET' '/Home/FilterDiscoveryTargets' $null).Json.ids
        Invoke-Step 'GET' '/Home/CheckIfLoginRequired' $null | Out-Null
        $disc = Invoke-Step 'POST' '/Home/StartDiscovery' @{ ids = @($ids) } 900
        Write-Log "Discovery: $(Get-Short $disc)"
    }
    'inventory' {
        Open-Session
        Add-InventoryCredential
        Write-Output "Guest discovery credentials: $(Get-Short (Invoke-Step 'GET' '/Home/GetAllSmartCredentials' $null))"
    }
    'status' {
        if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 40 }
        Open-Session
        Write-Output "Targets: $(Get-Short (Invoke-Step 'GET' '/Home/GetAllTargets' $null))"
        Write-Output "Discovery credentials: $(Get-Short (Invoke-Step 'GET' '/Home/GetAllCredentials' $null))"
        Write-Output "Guest discovery credentials: $(Get-Short (Invoke-Step 'GET' '/Home/GetAllSmartCredentials' $null))"
    }
}
