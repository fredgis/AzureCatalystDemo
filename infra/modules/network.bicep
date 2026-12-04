// Two networks:
// - "on-prem" (the customer datacenter, simulated): private servers, no public IP, no inbound from Internet.
// - "azure" (the target landing zone): SQL Managed Instance subnet and App Service integration subnet.
// The two are peered, which plays the role of the customer's VPN or ExpressRoute.
param location string
param tags object
param onpremVnetName string
param onpremAddressSpace string
param serversSubnetPrefix string
param applianceSubnetPrefix string
param azureVnetName string
param azureAddressSpace string
param miSubnetPrefix string
param appSubnetPrefix string
param peSubnetPrefix string
// True once SQL Managed Instance owns its subnet: the service then adds its own rules and routes to the
// NSG and route table, which must not be redeployed (it would remove them).
param miNetworkLocked bool = false

// Azure platform address used by Bastion Developer to reach the VMs.
var azurePlatformIp = '168.63.129.16'

resource nsgServers 'Microsoft.Network/networkSecurityGroups@2024-07-01' = {
  name: 'nsg-contoso-servers'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowApplianceDiscovery'
        properties: {
          description: 'Catalyst appliance: WinRM (inventory, web apps, dependencies) and SQL (deep discovery).'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRanges: ['5985', '5986', '1433']
          sourceAddressPrefix: applianceSubnetPrefix
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 100
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowBastionDeveloperRdp'
        properties: {
          description: 'Bastion Developer (free SKU) reaches VMs through the Azure platform address.'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: azurePlatformIp
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
      {
        name: 'DenyInternetInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 4000
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource nsgAppliance 'Microsoft.Network/networkSecurityGroups@2024-07-01' = {
  name: 'nsg-contoso-appliance'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowBastionDeveloperRdp'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '3389'
          sourceAddressPrefix: azurePlatformIp
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
      {
        name: 'DenyInternetInbound'
        properties: {
          protocol: '*'
          sourcePortRange: '*'
          destinationPortRange: '*'
          sourceAddressPrefix: 'Internet'
          destinationAddressPrefix: '*'
          access: 'Deny'
          priority: 4000
          direction: 'Inbound'
        }
      }
    ]
  }
}

// SQL Managed Instance requires an NSG and a route table on its delegated subnet. Created once only.
var nsgMiName = 'nsg-contoso-sqlmi'
var rtMiName = 'rt-contoso-sqlmi'

resource nsgMi 'Microsoft.Network/networkSecurityGroups@2024-07-01' = if (!miNetworkLocked) {
  name: nsgMiName
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'AllowVirtualNetworkSql'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '1433'
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 110
          direction: 'Inbound'
        }
      }
      {
        name: 'AllowVirtualNetworkRedirect'
        properties: {
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '11000-11999'
          sourceAddressPrefix: 'VirtualNetwork'
          destinationAddressPrefix: '*'
          access: 'Allow'
          priority: 120
          direction: 'Inbound'
        }
      }
    ]
  }
}

resource rtMi 'Microsoft.Network/routeTables@2024-07-01' = if (!miNetworkLocked) {
  name: rtMiName
  location: location
  tags: tags
  properties: {}
}

// Outbound access for the private servers uses the platform default (free) instead of a NAT gateway:
// the customer's proxy is simulated without an hourly cost. No inbound access from the Internet.
resource onpremVnet 'Microsoft.Network/virtualNetworks@2024-07-01' = {
  name: onpremVnetName
  location: location
  tags: tags
  properties: {
    addressSpace: { addressPrefixes: [onpremAddressSpace] }
    subnets: [
      {
        name: 'snet-servers'
        properties: {
          addressPrefix: serversSubnetPrefix
          networkSecurityGroup: { id: nsgServers.id }
          defaultOutboundAccess: true
        }
      }
      {
        name: 'snet-appliance'
        properties: {
          addressPrefix: applianceSubnetPrefix
          networkSecurityGroup: { id: nsgAppliance.id }
          defaultOutboundAccess: true
        }
      }
    ]
  }
}

resource azureVnet 'Microsoft.Network/virtualNetworks@2024-07-01' = {
  name: azureVnetName
  location: location
  tags: tags
  dependsOn: [nsgMi, rtMi]
  properties: {
    addressSpace: { addressPrefixes: [azureAddressSpace] }
    subnets: [
      {
        name: 'snet-sqlmi'
        properties: {
          addressPrefix: miSubnetPrefix
          networkSecurityGroup: { id: resourceId('Microsoft.Network/networkSecurityGroups', nsgMiName) }
          routeTable: { id: resourceId('Microsoft.Network/routeTables', rtMiName) }
          delegations: [
            {
              name: 'ManagedInstanceDelegation'
              properties: { serviceName: 'Microsoft.Sql/managedInstances' }
            }
          ]
        }
      }
      {
        name: 'snet-appservice'
        properties: {
          addressPrefix: appSubnetPrefix
          delegations: [
            {
              name: 'AppServiceDelegation'
              properties: { serviceName: 'Microsoft.Web/serverFarms' }
            }
          ]
        }
      }
      {
        name: 'snet-privateendpoints'
        properties: {
          addressPrefix: peSubnetPrefix
          privateEndpointNetworkPolicies: 'Disabled'
        }
      }
    ]
  }
}

resource peerOnpremToAzure 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-07-01' = {
  parent: onpremVnet
  name: 'onprem-to-azure'
  properties: {
    remoteVirtualNetwork: { id: azureVnet.id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: false
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}

resource peerAzureToOnprem 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2024-07-01' = {
  parent: azureVnet
  name: 'azure-to-onprem'
  properties: {
    remoteVirtualNetwork: { id: onpremVnet.id }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: false
    allowGatewayTransit: false
    useRemoteGateways: false
  }
}

output onpremVnetId string = onpremVnet.id
output serversSubnetId string = onpremVnet.properties.subnets[0].id
output applianceSubnetId string = onpremVnet.properties.subnets[1].id
output azureVnetId string = azureVnet.id
output miSubnetId string = azureVnet.properties.subnets[0].id
output appSubnetId string = azureVnet.properties.subnets[1].id
output peSubnetId string = azureVnet.properties.subnets[2].id
