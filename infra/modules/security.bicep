targetScope = 'resourceGroup'

param location string
param keyVaultName string
param tenantId string
param tags object = {}
param adminObjectIds array = []
param enablePurgeProtection bool = false

param keyVaultAdministratorRoleDefinitionId string = '00482a5a-887f-4fb3-b363-3b7fe8e74483'

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: tags
  properties: {
    tenantId: tenantId
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 7
    enablePurgeProtection: enablePurgeProtection
    sku: {
      family: 'A'
      name: 'standard'
    }
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'AzureServices'
    }
  }
}

resource keyVaultAdminAssignments 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for objectId in adminObjectIds: {
  name: guid(keyVault.id, objectId, keyVaultAdministratorRoleDefinitionId)
  scope: keyVault
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', keyVaultAdministratorRoleDefinitionId)
    principalId: objectId
    principalType: 'User'
  }
}]

output keyVaultId string = keyVault.id
output keyVaultName string = keyVault.name
