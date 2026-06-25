targetScope = 'subscription'

param prefix string = 'alz'
param location string = 'eastus'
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
param enablePrivateDns bool = false
param enableKeyVault bool = false
param enablePolicies bool = false

param hubAddressSpace string = '10.0.0.0/16'

param hubSubnetCidrs object = {
  firewall: '10.0.0.0/24'
  gateway: '10.0.1.0/24'
  bastion: '10.0.2.0/26'
  dns: '10.0.3.0/24'
  management: '10.0.4.0/24'
}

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
]

param privateDnsZoneNames array = []
param policyAssignments array = []

var baseTags = union({
  deployedBy: 'bicep'
}, tags)

// ✅ Simplified for compatibility
var enabledSpokes = spokeConfigurations

// ✅ Create Connectivity RG
resource connectivityRg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupNames.connectivity
  location: location
  tags: baseTags
}

// ✅ Create Spoke RGs
resource spokeRgs 'Microsoft.Resources/resourceGroups@2024-03-01' = [
  for spoke in enabledSpokes: {
    name: spoke.resourceGroupName
    location: location
    tags: baseTags
  }
]

// ✅ Hub Deployment 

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

// ✅ Spoke Deployment 

module spokeNetworks 'modules/spokeNetwork.bicep' = [
  for (spoke, i) in enabledSpokes: {
    name: 'spoke-${i}'
    scope: resourceGroup(spoke.resourceGroupName)

    dependsOn: [
      spokeRgs       // ensures RGs exist
      hubNetwork     // ensures hub exists first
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

// ✅ Outputs
output hubVnetId string = hubNetwork.outputs.hubVnetId
output spokeVnetIds array = [for (spoke, i) in enabledSpokes: spokeNetworks[i].outputs.spokeVnetId]