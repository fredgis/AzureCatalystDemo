// Key Vaults created by Azure Catalyst when the appliance key is generated. The tenant policy turns off
// their public network access, so the appliance reaches them through a private endpoint in the
// "on-prem" network, like a customer with a private link to Azure.
targetScope = 'resourceGroup'

param location string = resourceGroup().location
param tags object
param keyVaultNames array
param applianceSubnetId string
param onpremVnetId string

resource zone 'Microsoft.Network/privateDnsZones@2024-06-01' = {
  name: 'privatelink.vaultcore.azure.net'
  location: 'global'
  tags: tags
}

resource link 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01' = {
  parent: zone
  name: 'link-onprem'
  location: 'global'
  tags: tags
  properties: {
    virtualNetwork: { id: onpremVnetId }
    registrationEnabled: false
  }
}

resource vaults 'Microsoft.KeyVault/vaults@2023-07-01' existing = [for name in keyVaultNames: {
  name: name
}]

resource endpoints 'Microsoft.Network/privateEndpoints@2024-07-01' = [for (name, i) in keyVaultNames: {
  name: 'pe-${name}'
  location: location
  tags: tags
  properties: {
    subnet: { id: applianceSubnetId }
    privateLinkServiceConnections: [
      {
        name: 'vault'
        properties: {
          privateLinkServiceId: vaults[i].id
          groupIds: ['vault']
        }
      }
    ]
  }
}]

resource zoneGroups 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-07-01' = [for (name, i) in keyVaultNames: {
  parent: endpoints[i]
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'vault'
        properties: { privateDnsZoneId: zone.id }
      }
    ]
  }
}]
