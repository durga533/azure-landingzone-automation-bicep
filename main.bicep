targetScope = 'subscription'

@description('Name of the azd environment. Set automatically by the Azure Developer CLI. Leave empty when deploying with the Azure CLI or the portal.')
param environmentName string = ''

param prefix string = 'alz'
param location string = deployment().location
param tags object = {}

param resourceGroupNames object = {
  connectivity: 'rg-alz-connectivity'
  monitoring: 'rg-alz-monitoring'
  security: 'rg-alz-security'
}

param enableFirewall bool = false
param enableBastion bool = false
param enableVpnGateway bool = false
param enableDdos bool = false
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

// ✅ Default: prod + nonprod
param spokeConfigurations array = [
  {
    name: 'nonprod'
    environment: 'nonprod'
    resourceGroupName: 'rg-alz-nonprod-network'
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
    resourceGroupName: 'rg-alz-prod-network'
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

var baseTags = union({
  deployedBy: 'bicep'
}, empty(environmentName) ? {} : {
  'azd-env-name': environmentName
}, tags)

var enabledSpokes = spokeConfigurations

// ✅ Resource Groups
resource connectivityRg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupNames.connectivity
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
  name: resourceGroupNames.monitoring
  location: location
  tags: baseTags
}

// ✅ HUB
module hubNetwork 'modules/hubNetwork.bicep' = {
  name: 'hub'
  scope: resourceGroup(resourceGroupNames.connectivity)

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

// ✅ SPOKES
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

// ✅ ✅ HUB → SPOKE 
module hubToSpokePeering 'modules/vnetPeering.bicep' = [
  for (spoke, i) in enabledSpokes: {
    name: 'hub-to-${spoke.name}'
    scope: resourceGroup(resourceGroupNames.connectivity)

    dependsOn: [
      hubNetwork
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

// ✅ SPOKE → HUB
module spokeToHubPeering 'modules/vnetPeering.bicep' = [
  for (spoke, i) in enabledSpokes: {
    name: 'spoke-to-hub-${spoke.name}'
    scope: resourceGroup(spoke.resourceGroupName)

    dependsOn: [
      hubNetwork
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

// ✅ OPTIONAL MONITORING
module monitoring 'modules/monitoring.bicep' = if (enableMonitoring) {
  name: 'monitoring'
  scope: resourceGroup(resourceGroupNames.monitoring)

  dependsOn: [
    monitoringRg
  ]

  params: {
    location: location
    workspaceName: 'law-${prefix}-${location}'
    tags: baseTags
  }
}

// ✅ OUTPUTS
output hubVnetId string = hubNetwork.outputs.hubVnetId
output spokeVnetIds array = [for (spoke, i) in enabledSpokes: spokeNetworks[i].outputs.spokeVnetId]