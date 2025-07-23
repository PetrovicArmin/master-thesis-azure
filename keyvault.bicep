// keyvault.bicep
// Basic Key Vault configuration for secure secret management in a containerized MEAN stack app
// This module creates a Key Vault and grants access to a managed identity (to be used by your app service/container)

@description('Name of the Key Vault')
param keyVaultName string = 'mean-keyvault'

@description('Location for the Key Vault')
param location string = resourceGroup().location

@description('Object ID of the managed identity or app that will access secrets (e.g. from App Service, Container App, or AKS)')
param accessObjectId string

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    accessPolicies: [
      {
        tenantId: subscription().tenantId
        objectId: accessObjectId
        permissions: {
          secrets: [ 'get', 'list' ]
        }
      }
    ]
    enabledForDeployment: true
    enabledForTemplateDeployment: true
    enabledForDiskEncryption: false
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
  }
}

output keyVaultName string = keyVault.name
output keyVaultUri string = keyVault.properties.vaultUri
