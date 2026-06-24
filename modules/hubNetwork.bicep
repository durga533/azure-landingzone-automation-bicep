targetScope = 'resourceGroup'

param prefix string
param location string
param tags object
param hubVnetName string
param hubAddressSpace string = '10.0.0.0/16'
param hubSubnetCidrs object = {
  firewall: '10.0.0.0/24'
  gateway: '10.0.1.0/24'
  bastion: '10.0.2.0/26'
  dns: '10.0.3.0/24'
  management: '10.0.4.0/24'
}
param enableFirewall bool = false
param enableBastion bool = false
param enableVpnGateway bool = false
param enableDdos bool = false
param enablePrivateDns bool = false
param privateDnsZoneNames array = []

@allowed([
  'Standard'
  'Premium'
])
param firewallTier string = 'Standard'

@allowed([
  'Basic'
  'Standard'
])
param bastionSku string = 'Basic'

@allowed([
  'VpnGw1'
  'VpnGw2'
  'VpnGw3'
])
param vpnGatewaySku string = 'VpnGw1'

resource ddosPlan 'Microsoft.Network/ddosProtectionPlans@2023-11-01' = if (enableDdos) {
  name: 'ddos-${prefix}-${location}'
  location: location
  tags: tags
}

var firewallSubnet = enableFirewall ? [
  {
    name: 'AzureFirewallSubnet'
    addressPrefix: contains(hubSubnetCidrs, 'firewall') ? hubSubnetCidrs.firewall : '10.0.0.0/24'
  }
] : []

var gatewaySubnet = enableVpnGateway ? [
  {
    name: 'GatewaySubnet'
    addressPrefix: contains(hubSubnetCidrs, 'gateway') ? hubSubnetCidrs.gateway : '10.0.1.0/24'
  }
] : []

var bastionSubnet = enableBastion ? [
  {
    name: 'AzureBastionSubnet'
    addressPrefix: contains(hubSubnetCidrs, 'bastion') ? hubSubnetCidrs.bastion : '10.0.2.0/26'
  }
] : []

var baseSubnets = [
  {
    name: 'AzureDnsSubnet'
    addressPrefix: contains(hubSubnetCidrs, 'dns') ? hubSubnetCidrs.dns : '10.0.3.0/24'
  }
  {
    name: 'ManagementSubnet'
    addressPrefix: contains(hubSubnetCidrs, 'management') ? hubSubnetCidrs.management : '10.0.4.0/24'
  }
]

var hubSubnets = concat(firewallSubnet, gatewaySubnet, bastionSubnet, baseSubnets)

var hubSubnetObjects = [for subnet in hubSubnets: {
  name: subnet.name
  properties: {
    addressPrefix: subnet.addressPrefix
  }
}]

var hubVnetProperties = union({
  addressSpace: {
    addressPrefixes: [
      hubAddressSpace
    ]
  }
  subnets: hubSubnetObjects
}, enableDdos ? {
  enableDdosProtection: true
  ddosProtectionPlan: {
    id: ddosPlan.id
  }
} : {})

resource hubVnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: hubVnetName
  location: location
  tags: tags
  properties: hubVnetProperties
}

resource firewallPublicIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = if (enableFirewall) {
  name: 'pip-${prefix}-azfw-${location}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource azureFirewall 'Microsoft.Network/azureFirewalls@2023-11-01' = if (enableFirewall) {
  name: 'azfw-${prefix}-${location}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'AZFW_VNet'
      tier: firewallTier
    }
    ipConfigurations: [
      {
        name: 'fw-ipconfig'
        properties: {
          subnet: {
            id: '${hubVnet.id}/subnets/AzureFirewallSubnet'
          }
          publicIPAddress: {
            id: firewallPublicIp.id
          }
        }
      }
    ]
  }
}

resource bastionPublicIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = if (enableBastion) {
  name: 'pip-${prefix}-bas-${location}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource bastionHost 'Microsoft.Network/bastionHosts@2023-11-01' = if (enableBastion) {
  name: 'bas-${prefix}-${location}'
  location: location
  tags: tags
  sku: {
    name: bastionSku
  }
  properties: {
    ipConfigurations: [
      {
        name: 'bastion-ipconfig'
        properties: {
          subnet: {
            id: '${hubVnet.id}/subnets/AzureBastionSubnet'
          }
          publicIPAddress: {
            id: bastionPublicIp.id
          }
        }
      }
    ]
  }
}

resource vpnGatewayPublicIp 'Microsoft.Network/publicIPAddresses@2023-11-01' = if (enableVpnGateway) {
  name: 'pip-${prefix}-vpngw-${location}'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource vpnGateway 'Microsoft.Network/virtualNetworkGateways@2023-11-01' = if (enableVpnGateway) {
  name: 'vpngw-${prefix}-${location}'
  location: location
  tags: tags
  properties: {
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    activeActive: false
    enableBgp: false
    sku: {
      name: vpnGatewaySku
      tier: vpnGatewaySku
    }
    ipConfigurations: [
      {
        name: 'default'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: '${hubVnet.id}/subnets/GatewaySubnet'
          }
          publicIPAddress: {
            id: vpnGatewayPublicIp.id
          }
        }
      }
    ]
  }
}

resource privateDnsZones 'Microsoft.Network/privateDnsZones@2020-06-01' = [for zoneName in privateDnsZoneNames: if (enablePrivateDns) {
  name: zoneName
  location: 'global'
  tags: tags
}]

resource privateDnsZoneLinks 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = [for (zoneName, i) in privateDnsZoneNames: if (enablePrivateDns) {
  name: '${zoneName}/link-${prefix}-hub'
  location: 'global'
  tags: tags
  properties: {
    registrationEnabled: false
    virtualNetwork: {
      id: hubVnet.id
    }
  }
  dependsOn: [
    privateDnsZones
  ]
}]

output hubVnetId string = hubVnet.id
output hubVnetName string = hubVnet.name
output firewallPrivateIp string = enableFirewall ? azureFirewall!.properties.ipConfigurations[0].properties.privateIPAddress : ''
output firewallId string = enableFirewall ? azureFirewall!.id : ''
output bastionId string = enableBastion ? bastionHost!.id : ''
output vpnGatewayId string = enableVpnGateway ? vpnGateway!.id : ''
