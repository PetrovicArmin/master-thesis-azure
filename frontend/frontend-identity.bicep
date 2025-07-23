
type Identity = {
  clientId: string
  principalId: string
  tenantId: string
  id: string
}

@description('Name of the frontend App Service')
param frontendAppName string = 'mean-frontend-app'
@description('Resource group location')
param location string = resourceGroup().location

// User-assigned managed identity for pulling from ACR and accessing Key Vault
resource frontendIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${frontendAppName}-identity'
  location: location
}

output frontendIdentity Identity = {
  clientId: frontendIdentity.properties.clientId
  principalId: frontendIdentity.properties.principalId
  tenantId: frontendIdentity.properties.tenantId
  id: frontendIdentity.id
}
