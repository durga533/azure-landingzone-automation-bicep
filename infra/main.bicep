targetScope = 'subscription'

@description('Name of the azd environment. Set automatically by the Azure Developer CLI. Leave empty when deploying with the Azure CLI or the portal.')
param environmentName string = ''

@description('Prefix used to name all landing zone resources.')
param prefix string = 'alz'

@description('Azure region into which the landing zone is deployed.')
param location string

@description('Tags applied to every resource group created by this template.')
param tags object = {}

@description('Optional. Overrides for the platform resource group names. Any name not supplied is derived automatically.')
param resourceGroupNames object = {}

param enableFirewall bool = false
param enableBastion bool = false
param enableVpnGateway bool = false
param enableNatGateway bool = false
param enableMonitoring bool = false

param hubAddressSpace string = '10.0.0.0/16'

param hubSubnetCidrs object = {
  firewall: '10.0.0.0/24'
  gateway: '10.0.1.0/24'
  bastion: '10.0.2.0/26'
  dns: '10.0.3.0/24'
  management: '10.0.4.0/24'
}

@description('Spoke environments to deploy. Defaults to one non-production and one production spoke. Omit resourceGroupName to have it derived automatically.')
param spokeConfigurations array = [
  {
    name: 'nonprod'
    environment: 'nonprod'
    addressSpace: '10.20.0.0/16'
    subnetCidrs: {
      frontend: '10.20.1.0/24'
      application: '10.20.2.0/24'
      database: '10.20.3.0/24'
      privateEndpoints: '10.20.4.0/24'
      management: '10.20.5.0/24'
    }
  }
  {
    name: 'prod'
    environment: 'prod'
    addressSpace: '10.30.0.0/16'
    subnetCidrs: {
      frontend: '10.30.1.0/24'
      application: '10.30.2.0/24'
      database: '10.30.3.0/24'
      privateEndpoints: '10.30.4.0/24'
      management: '10.30.5.0/24'
    }
  }
]

// Naming token. Prefer the azd environment name so that repeated deployments
// into the same subscription do not collide, and fall back to the prefix for
// Azure CLI and portal deployments where environmentName is not supplied.
var nameToken = empty(environmentName) ? prefix : '${prefix}-${environmentName}'

var defaultResourceGroupNames = {
  connectivity: 'rg-${nameToken}-connectivity'
  monitoring: 'rg-${nameToken}-monitoring'
  security: 'rg-${nameToken}-security'
}

var rgNames = union(defaultResourceGroupNames, resourceGroupNames)

var baseTags = union({
  deployedBy: 'bicep'
}, empty(environmentName) ? {} : {
  'azd-env-name': environmentName
}, tags)

var enabledSpokes = [for spoke in spokeConfigurations: union(spoke, {
  resourceGroupName: spoke.?resourceGroupName ?? 'rg-${nameToken}-${spoke.name}-network'
})]

// Platform resource groups
resource connectivityRg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: rgNames.connectivity
  location: location
  tags: baseTags
}

resource spokeRgs 'Microsoft.Resources/resourceGroups@2024-03-01' = [
  for spoke in enabledSpokes: {
    name: spoke.resourceGroupName
    location: location
    tags: baseTags
  }
]

resource monitoringRg 'Microsoft.Resources/resourceGroups@2024-03-01' = if (enableMonitoring) {
  name: rgNames.monitoring
  location: location
  tags: baseTags
}

// Hub virtual network
module hubNetwork 'modules/hubNetwork.bicep' = {
  name: 'hub'
  scope: resourceGroup(rgNames.connectivity)

  dependsOn: [
    connectivityRg
  ]

  params: {
    prefix: prefix
    location: location
    tags: baseTags
    hubVnetName: 'vnet-${prefix}-hub'
    hubAddressSpace: hubAddressSpace
    hubSubnetCidrs: hubSubnetCidrs
    enableFirewall: enableFirewall
    enableBastion: enableBastion
    enableVpnGateway: enableVpnGateway
  }
}

// Spoke virtual networks
module spokeNetworks 'modules/spokeNetwork.bicep' = [
  for (spoke, i) in enabledSpokes: {
    name: 'spoke-${i}'
    scope: resourceGroup(spoke.resourceGroupName)

    dependsOn: [
      spokeRgs
      hubNetwork
    ]

    params: {
      prefix: prefix
      location: location
      tags: baseTags
      spokeName: spoke.name
      environmentName: spoke.environment
      vnetName: 'vnet-${prefix}-${spoke.name}'
      addressSpace: spoke.addressSpace
      subnetCidrs: spoke.subnetCidrs
      enableNatGateway: enableNatGateway
    }
  }
]

// Hub to spoke peering
module hubToSpokePeering 'modules/vnetPeering.bicep' = [
  for (spoke, i) in enabledSpokes: {
    name: 'hub-to-${spoke.name}'
    scope: resourceGroup(rgNames.connectivity)

    dependsOn: [
      spokeNetworks
    ]

    params: {
      localVnetName: hubNetwork.outputs.hubVnetName
      peeringName: 'peer-hub-${spoke.name}'
      remoteVnetId: spokeNetworks[i].outputs.spokeVnetId
      allowGatewayTransit: enableVpnGateway
    }
  }
]

// Spoke to hub peering
module spokeToHubPeering 'modules/vnetPeering.bicep' = [
  for (spoke, i) in enabledSpokes: {
    name: 'spoke-to-hub-${spoke.name}'
    scope: resourceGroup(spoke.resourceGroupName)

    dependsOn: [
      spokeNetworks
    ]

    params: {
      localVnetName: 'vnet-${prefix}-${spoke.name}'
      peeringName: 'peer-${spoke.name}-hub'
      remoteVnetId: hubNetwork.outputs.hubVnetId
      useRemoteGateways: enableVpnGateway
    }
  }
]

// Optional Log Analytics workspace
module monitoring 'modules/monitoring.bicep' = if (enableMonitoring) {
  name: 'monitoring'
  scope: resourceGroup(rgNames.monitoring)

  dependsOn: [
    monitoringRg
  ]

  params: {
    location: location
    workspaceName: 'law-${prefix}-${location}'
    tags: baseTags
  }
}

// Outputs
output hubVnetId string = hubNetwork.outputs.hubVnetId
output spokeVnetIds array = [for (spoke, i) in enabledSpokes: spokeNetworks[i].outputs.spokeVnetId]
