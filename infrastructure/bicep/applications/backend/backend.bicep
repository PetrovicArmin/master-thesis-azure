// backend.bicep
// Bicep module for deploying a containerized Express (Node.js) backend app on Azure App Service for Containers
// Integrates with ACR, Key Vault, and VNet (if needed)
// All parameters are designed for modular use in a main.bicep composition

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
@description('App Service Plan name')
param appServicePlanName string = 'mean-backend-plan'
@description('ACR login server (output from acr.bicep)')
param acrLoginServer string
@description('ACR image name (e.g. backend:latest)')
param acrImageName string
@description('ACR resource id (for managed identity access)')
param acrResourceId string
@description('Key Vault name (for secret references)')
param keyVaultName string

@description('List of environment variables to fetch from Key Vault, as array of objects: [{ key: <keyvault secret name>, value: <app env var name> }]')
param envSecretNames array = []

@description('User-assigned managed identity resource for the backend app')
param backendIdentity Identity


@description('App subnet id for VNet integration')
param appSubnetId string

@description('Subnet ID for Private Endpoint')
param privateEndpointSubnetId string

// App Service Plan (Linux, Standard S1)
resource backendPlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: appServicePlanName
  location: location
  sku: {
    name: 'S1'
    tier: 'Standard'
    size: 'S1'
    capacity: 3 // Horizontalno skaliranje na 3 instance backend-a
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

// Grant Key Vault secrets get/list to the managed identity
resource kvAccessBackend 'Microsoft.KeyVault/vaults/accessPolicies@2023-07-01' = {
  name: '${keyVaultName}/add'
  properties: {
    accessPolicies: [
      {
        tenantId: subscription().tenantId
        objectId: backendIdentity.principalId
        permissions: {
          secrets: [ 'get', 'list', 'set' ]
        }
      }
      {
        tenantId: subscription().tenantId
        objectId: backendApp.identity.principalId
        permissions: {
          secrets: [ 'get', 'list', 'set' ]
        }
      }
    ]
  }
}

// Reference to existing ACR resource for correct scope
resource existingAcr 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = {
  name: split(acrResourceId, '/')[8]
}

// Grant ACR pull permission to the managed identity
resource acrRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acrResourceId, backendIdentity.id, 'acrpull')
  scope: existingAcr
  properties: {
    principalId: backendIdentity.principalId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d') // AcrPull
    principalType: 'ServicePrincipal'
  }
}

// Grant ACR pull permission to the SystemAssigned identity of the App Service
resource acrRoleAssignmentSystem 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acrResourceId, backendApp.id, 'acrpull-system')
  scope: existingAcr
  properties: {
    principalId: backendApp.identity.principalId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d') // AcrPull
    principalType: 'ServicePrincipal'
  }
}

// Default app settings for ACR authentication
var defaultAppSettings = [
  {
    name: 'DOCKER_REGISTRY_SERVER_URL'
    value: 'https://${acrLoginServer}'
  }
  {
    name: 'DOCKER_REGISTRY_SERVER_IDENTITY_RESOURCE_ID'
    value: backendIdentity.id
  }
  {
    name: 'WEBSITES_PORT'
    value: '8080'
  }
]

// Environment variable settings only from Key Vault (custom mapping)
var envSettings = [
  for mapping in envSecretNames: {
    name: mapping.value
    value: '@Microsoft.KeyVault(SecretUri=https://${keyVaultName}.vault.azure.net/secrets/${mapping.key}/)'
  }
]

// Final appSettings array for App Service
var mergedAppSettings = concat(defaultAppSettings, envSettings)


// App Service for the backend container (public access disabled)
resource backendApp 'Microsoft.Web/sites@2023-01-01' = {
  name: backendAppName
  location: location
  identity: {
    type: 'SystemAssigned, UserAssigned'
    userAssignedIdentities: {
      '${backendIdentity.id}': {}
    }
  }
  properties: {
    serverFarmId: backendPlan.id
    siteConfig: {
      linuxFxVersion: 'DOCKER|${acrLoginServer}/${acrImageName}'
      appSettings: mergedAppSettings
      alwaysOn: true
    }
    httpsOnly: true
    publicNetworkAccess: 'Disabled'
    virtualNetworkSubnetId: appSubnetId
  }
  dependsOn: [acrRoleAssignment]
}

// Private Endpoint for backend App Service
resource backendPrivateEndpoint 'Microsoft.Network/privateEndpoints@2023-05-01' = {
  name: '${backendAppName}-pe'
  location: location
  properties: {
    subnet: {
      id: privateEndpointSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'backendAppConnection'
        properties: {
          privateLinkServiceId: backendApp.id
          groupIds: [ 'sites' ]
        }
      }
    ]
  }
}

// Outputs for main.bicep composition and further automation

output backendAppName string = backendApp.name
output backendAppUrl string = 'https://${backendApp.properties.defaultHostName}'
output backendIdentityId string = backendIdentity.id
output backendAppFqdn string = '${backendAppName}.privatelink.azurewebsites.net'
output backendPlanName string = backendPlan.name
