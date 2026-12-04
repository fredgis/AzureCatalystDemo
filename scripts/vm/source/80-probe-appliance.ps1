# Runs inside CONTOSO-SQL14 through a Run Command. Checks from the customer network whether the
# appliance configuration manager listens on port 44368. The appliance VM itself has no Azure guest
# agent once installed (the installer turns it off on Azure VMs), so it is probed from here.
param([Parameter(Mandatory)][string]$ApplianceIp)

$client = New-Object System.Net.Sockets.TcpClient
try {
    $open = $client.ConnectAsync($ApplianceIp, 44368).Wait(5000) -and $client.Connected
}
catch { $open = $false }
finally { $client.Dispose() }
Write-Output ('{"applianceIp":"' + $ApplianceIp + '","configManagerListening":' + $(if ($open) { 'true' } else { 'false' }) + '}')
