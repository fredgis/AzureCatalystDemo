// Stage 3: the two private VMs of the simulated customer datacenter.
targetScope = 'resourceGroup'

param location string = resourceGroup().location
param tags object
param serversSubnetId string
param applianceSubnetId string
param vmSettings object
@secure()
param adminPassword string
// The appliance VM is created once: its installer turns off the Azure guest agent, after which any VM
// update would wait for an agent that never answers (see docs/adr/0007).
param deployAppliance bool = true

// Customer server: Windows Server 2019 + SQL Server 2014 Express + IIS (installed by scripts).
module source 'modules/vm.bicep' = {
  name: 'vm-source'
  params: {
    location: location
    tags: tags
    name: vmSettings.sourceName
    size: vmSettings.sourceSize
    imageSku: '2019-datacenter-smalldisk-g2'
    osDiskSizeGB: 64
    subnetId: serversSubnetId
    privateIp: vmSettings.sourcePrivateIp
    adminUser: vmSettings.adminUser
    adminPassword: adminPassword
    autoShutdownTime: vmSettings.autoShutdownTime
    timeZoneId: vmSettings.timeZone
  }
}

// Azure Catalyst appliance host: Windows Server 2022 (required by the appliance installer).
module appliance 'modules/vm.bicep' = if (deployAppliance) {
  name: 'vm-appliance'
  params: {
    location: location
    tags: tags
    name: vmSettings.applianceName
    size: vmSettings.applianceSize
    imageSku: '2022-datacenter-g2'
    osDiskSizeGB: 128
    subnetId: applianceSubnetId
    privateIp: vmSettings.appliancePrivateIp
    adminUser: vmSettings.adminUser
    adminPassword: adminPassword
    autoShutdownTime: vmSettings.autoShutdownTime
    timeZoneId: vmSettings.timeZone
  }
}

output sourceVmId string = source.outputs.id
