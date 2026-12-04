# Runs inside CONTOSO-SQL14 through a Run Command. Prepares what the Azure Catalyst appliance needs
# to discover this workgroup server over WinRM: a local administrator account (inventory, web apps and
# agentless dependency analysis), remote access for local accounts, and WinRM open to the appliance only.
param(
    [Parameter(Mandatory)][string]$ScanPassword,
    [string]$ApplianceSubnet = '10.10.2.0/24'
)
$ErrorActionPreference = 'Stop'

$secure = ConvertTo-SecureString $ScanPassword -AsPlainText -Force
if (-not (Get-LocalUser -Name 'catalystscan' -ErrorAction SilentlyContinue)) {
    New-LocalUser -Name 'catalystscan' -Password $secure -PasswordNeverExpires -AccountNeverExpires `
        -Description 'Azure Catalyst appliance discovery' | Out-Null
    Write-Output 'DONE  Local account catalystscan'
}
else {
    Set-LocalUser -Name 'catalystscan' -Password $secure
    Write-Output 'OK    Local account catalystscan'
}
if (-not (Get-LocalGroupMember -Group 'Administrators' -Member 'catalystscan' -ErrorAction SilentlyContinue)) {
    Add-LocalGroupMember -Group 'Administrators' -Member 'catalystscan'
}

# Workgroup server: let local administrators use remote management (UAC remote restrictions).
$policy = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
if ((Get-ItemProperty -Path $policy -Name LocalAccountTokenFilterPolicy -ErrorAction SilentlyContinue).LocalAccountTokenFilterPolicy -ne 1) {
    Set-ItemProperty -Path $policy -Name LocalAccountTokenFilterPolicy -Value 1 -Type DWord
    Write-Output 'DONE  LocalAccountTokenFilterPolicy'
}
else { Write-Output 'OK    LocalAccountTokenFilterPolicy' }

Enable-PSRemoting -Force -SkipNetworkProfileCheck | Out-Null
if (-not (Get-NetFirewallRule -Name 'Contoso-WinRM-Appliance' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'Contoso-WinRM-Appliance' -DisplayName 'WinRM (Catalyst appliance)' -Direction Inbound `
        -Protocol TCP -LocalPort 5985, 5986 -RemoteAddress $ApplianceSubnet -Action Allow | Out-Null
    Write-Output 'DONE  WinRM firewall rule for the appliance'
}
else {
    Set-NetFirewallRule -Name 'Contoso-WinRM-Appliance' -NewDisplayName 'WinRM (Catalyst appliance)'
    Write-Output 'OK    WinRM firewall rule'
}
