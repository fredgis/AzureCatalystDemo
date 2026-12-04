// Stage 2: SQL Managed Instance (long-running creation, deployed without waiting).
targetScope = 'resourceGroup'

param location string = resourceGroup().location
param tags object
param name string
param storageAccountName string
param miSubnetId string
param vCores int
param storageGb int
param freeOffer bool
param entraAdminLogin string
param entraAdminObjectId string
param scheduleTimeZoneId string

module mi 'modules/sqlmi.bicep' = {
  name: 'sqlmi-instance'
  params: {
    location: location
    tags: tags
    name: name
    subnetId: miSubnetId
    vCores: vCores
    storageGb: storageGb
    freeOffer: freeOffer
    entraAdminLogin: entraAdminLogin
    entraAdminObjectId: entraAdminObjectId
    storageAccountName: storageAccountName
    scheduleTimeZoneId: scheduleTimeZoneId
  }
}

output name string = mi.outputs.name
output fqdn string = mi.outputs.fqdn
output principalId string = mi.outputs.principalId
