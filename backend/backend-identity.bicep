
type Identity = {
  clientId: string
  principalId: string
  tenantId: string
  id: string
}

@description('Name of the backend App Service')
param backendAppName string = 'mean-backend-app'
@description('Resource group location')
param location string = resourceGroup().location

// User-assigned managed identity for pulling from ACR and accessing Key Vault
resource backendIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${backendAppName}-identity'
  location: location
}

output backendIdentity Identity = {
  clientId: backendIdentity.properties.clientId
  principalId: backendIdentity.properties.principalId
  tenantId: backendIdentity.properties.tenantId
  id: backendIdentity.id
}
