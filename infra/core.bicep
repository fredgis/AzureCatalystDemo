// Stage 1: networks, private storage, App Service, Bastion Developer.
targetScope = 'resourceGroup'

param location string = resourceGroup().location
param namePrefix string
param tags object
param network object
param appServiceSku string
param operatorObjectId string
param authClientId string = ''
param miNetworkLocked bool = false

var suffix = take(uniqueString(resourceGroup().id), 6)

module net 'modules/network.bicep' = {
  name: 'network'
  params: {
    location: location
    tags: tags
    onpremVnetName: network.onpremVnet
    onpremAddressSpace: network.onpremAddressSpace
    serversSubnetPrefix: network.serversSubnet
    applianceSubnetPrefix: network.applianceSubnet
    azureVnetName: network.azureVnet
    azureAddressSpace: network.azureAddressSpace
    miSubnetPrefix: network.miSubnet
    appSubnetPrefix: network.appSubnet
    peSubnetPrefix: network.peSubnet
    miNetworkLocked: miNetworkLocked
  }
}

module st 'modules/storage.bicep' = {
  name: 'storage'
  params: {
    location: location
    tags: tags
    name: '${namePrefix}st${suffix}'
    operatorObjectId: operatorObjectId
    peSubnetId: net.outputs.peSubnetId
    onpremVnetId: net.outputs.onpremVnetId
    azureVnetId: net.outputs.azureVnetId
  }
}

module app 'modules/appservice.bicep' = {
  name: 'appservice'
  params: {
    location: location
    tags: tags
    planName: '${namePrefix}-asp'
    siteName: '${namePrefix}-orders-${suffix}'
    skuName: appServiceSku
    appSubnetId: net.outputs.appSubnetId
    authClientId: authClientId
  }
}

module bastion 'modules/bastion.bicep' = {
  name: 'bastion'
  params: {
    location: location
    tags: tags
    name: 'bas-contoso-onprem'
    vnetId: net.outputs.onpremVnetId
  }
}

output storageAccountName string = st.outputs.name
output blobEndpoint string = st.outputs.blobEndpoint
output siteName string = app.outputs.siteName
output siteHostName string = app.outputs.defaultHostName
output sitePrincipalId string = app.outputs.principalId
output serversSubnetId string = net.outputs.serversSubnetId
output applianceSubnetId string = net.outputs.applianceSubnetId
output miSubnetId string = net.outputs.miSubnetId
output bastionName string = bastion.outputs.name
output sqlMiName string = '${namePrefix}-sqlmi-${suffix}'
