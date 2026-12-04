# Runs inside CONTOSO-APPL (Windows Server 2022, as SYSTEM) through a Run Command.
# Installs the Azure Catalyst appliance for physical servers with the official installer script,
# without any prompt. Idempotent: skipped when the appliance is already installed.
# Registration (project key + device code) stays a manual step in the configuration manager.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

$configFile = 'C:\ProgramData\Microsoft Azure\Config\appliance.json'
function Test-ApplianceInstalled {
    $keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    [bool](Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object { "$($_.DisplayName)" -like '*Appliance Configuration Manager*' })
}
function Get-Registered {
    if (Test-Path $configFile) { return ((Get-Content $configFile -Raw | ConvertFrom-Json).IsApplianceRegistered -eq 'true') }
    return $false
}
if (Test-ApplianceInstalled) {
    Write-Output "OK    Appliance installed (registered: $(if (Get-Registered) { 'yes' } else { 'no' }))"
    return
}

$work = 'C:\Install'
$dir = Join-Path $work 'AzureMigrateInstaller'
$zip = Join-Path $work 'AzureMigrateInstaller.zip'
New-Item -ItemType Directory -Force -Path $work | Out-Null

if (-not (Test-Path (Join-Path $dir 'AzureMigrateInstaller.ps1'))) {
    if (-not (Test-Path $zip)) {
        # Same package as the portal download (about 800 MB).
        (New-Object System.Net.WebClient).DownloadFile('https://go.microsoft.com/fwlink/?linkid=2191847', $zip)
    }
    if (Test-Path $dir) { Remove-Item $dir -Recurse -Force }
    [IO.Compression.ZipFile]::ExtractToDirectory($zip, $dir)
    Write-Output "DONE  Installer package downloaded ($([math]::Round((Get-Item $zip).Length / 1MB)) MB)"
}

# Answers to the installer questions, in order: confirm the configuration given as parameters (yes),
# then, depending on the machine, install Microsoft Edge (yes) and remove Internet Explorer with an
# immediate reboot (no). Extra "N" lines make any unexpected question abort instead of waiting.
$answers = @('Y')
if (-not (Test-Path 'HKLM:\SOFTWARE\Clients\StartMenuInternet\Microsoft Edge')) { $answers += 'Y' }
$ie = Get-WindowsOptionalFeature -Online -FeatureName 'Internet-Explorer-Optional-amd64' -ErrorAction SilentlyContinue
if ($ie -and $ie.State -notin @('Disabled', 'DisabledWithPayloadRemoved')) { $answers += 'N' }
$answers += @('N', 'N')
$answerFile = Join-Path $work 'appliance-answers.txt'
Set-Content -Path $answerFile -Value $answers -Encoding ASCII

$log = Join-Path $work 'appliance-install.log'
$command = "& '$dir\AzureMigrateInstaller.ps1' -Scenario Physical -Cloud Public -PrivateEndpoint:`$false"
$p = Start-Process -FilePath powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $command) `
    -RedirectStandardInput $answerFile -RedirectStandardOutput $log -RedirectStandardError "$log.err" -WindowStyle Hidden -PassThru
if (-not $p.WaitForExit(75 * 60 * 1000)) {
    Stop-Process -Id $p.Id -Force
    throw "Appliance installation took too long. Log: $log"
}
# The installer opens the configuration manager in a browser at the end: close it in this session.
Get-Process -Name msedge -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq 0 } | Stop-Process -Force -ErrorAction SilentlyContinue

$tail = (Get-Content $log -Tail 15 -ErrorAction SilentlyContinue) -join "`n"
if (-not (Test-ApplianceInstalled)) {
    throw "Appliance installation failed (exit code $($p.ExitCode)). End of the log:`n$tail"
}
Write-Output "DONE  Azure Catalyst appliance installed (physical servers scenario, public endpoint)"
