// Bastion Developer: free SKU, browser-based RDP to one VM at a time, no public IP on the VMs.
param location string
param tags object
param name string
param vnetId string

resource bastion 'Microsoft.Network/bastionHosts@2024-07-01' = {
  name: name
  location: location
  tags: tags
  sku: { name: 'Developer' }
  properties: {
    virtualNetwork: { id: vnetId }
  }
}

output name string = bastion.name
