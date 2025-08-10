// deployer-identity.bicep
// Bicep modul za kreiranje user-assigned managed identity za deployment (npr. za pisanje sekreta u Key Vault)

@description('Lokacija za managed identity')
param location string = resourceGroup().location
@description('Naziv managed identity')
param identityName string = 'mean-deployer-identity'

resource deployerIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: identityName
  location: location
}

output principalId string = deployerIdentity.properties.principalId
output clientId string = deployerIdentity.properties.clientId
output resourceId string = deployerIdentity.id
