// frontend.bicep
// Bicep module for deploying a containerized Angular frontend app on Azure App Service for Containers
// Integrates with ACR, Key Vault, and VNet (if needed)
// All parameters are designed for modular use in a main.bicep composition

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
@description('App Service Plan name (output from backend.bicep)')
param appServicePlanName string = 'frontend-plan'
@description('ACR login server (output from acr.bicep)')
param acrLoginServer string
@description('ACR image name (e.g. frontend:latest)')
param acrImageName string
@description('ACR resource id (for managed identity access)')
param acrResourceId string
@description('Key Vault name (for secret references)')
param keyVaultName string

@description('List of environment variables to fetch from Key Vault, as array of objects: [{ key: <keyvault secret name>, value: <app env var name> }]')
param envSecretNames array = []

@description('API Gateway public URL (npr. https://myappgw.eastus.cloudapp.azure.com)')
param apiGatewayUrl string

@description('Frontend user-assigned managed identity')
param frontendIdentity Identity


resource frontendPlan 'Microsoft.Web/serverfarms@2023-01-01' = {
  name: appServicePlanName
  location: location
  sku: {
    name: 'S1'
    tier: 'Standard'
    size: 'S1'
    capacity: 1
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

// Reference to existing ACR resource for correct scope
resource existingAcr 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = {
  name: split(acrResourceId, '/')[8]
}

// Grant ACR pull permission to the managed identity
resource acrRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acrResourceId, frontendIdentity.id, 'acrpull')
  scope: existingAcr
  properties: {
    principalId: frontendIdentity.principalId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d') // AcrPull
    principalType: 'ServicePrincipal'
  }
}

// Grant ACR pull permission to the SystemAssigned identity of the App Service
resource acrRoleAssignmentSystem 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acrResourceId, frontendApp.id, 'acrpull-system')
  scope: existingAcr
  properties: {
    principalId: frontendApp.identity.principalId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d') // AcrPull
    principalType: 'ServicePrincipal'
  }
}

// Grant Key Vault secrets get/list to the managed identity
resource kvAccessFrontend 'Microsoft.KeyVault/vaults/accessPolicies@2023-07-01' = {
  name: '${keyVaultName}/add'
  properties: {
    accessPolicies: [
      {
        tenantId: subscription().tenantId
        objectId: frontendIdentity.principalId
        permissions: {
          secrets: [ 'get', 'list', 'set' ]
        }
      }
      {
        tenantId: subscription().tenantId
        objectId: frontendApp.identity.principalId
        permissions: {
          secrets: [ 'get', 'list', 'set' ]
        }
      }
    ]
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
    value: frontendIdentity.id
  }
  {
    name: 'AzureServicesAuthConnectionString'
    value: 'RunAs=App;AppId=${frontendIdentity.clientId}'
  }
  {
    name: 'WEBSITES_PORT'
    value: '8080'
  }
]

// Environment variable settings only from Key Vault (custom mapping)
var envSettings = [
  for mapping in envSecretNames: mapping.value == 'API_URL' ? {
    name: mapping.value
    value: apiGatewayUrl
  } : {
    name: mapping.value
    value: '@Microsoft.KeyVault(SecretUri=https://${keyVaultName}.vault.azure.net/secrets/${mapping.key}/)'
  }
]

// Final appSettings array for App Service
var mergedAppSettings = concat(defaultAppSettings, envSettings)


// App Service for the frontend container
resource frontendApp 'Microsoft.Web/sites@2023-01-01' = {
  name: frontendAppName
  location: location
  identity: {
    type: 'SystemAssigned, UserAssigned'
    userAssignedIdentities: {
      '${frontendIdentity.id}': {}
    }
  }
  properties: {
    serverFarmId: frontendPlan.id
    siteConfig: {
      linuxFxVersion: 'DOCKER|${acrLoginServer}/${acrImageName}'
      appSettings: mergedAppSettings
      alwaysOn: true
    }
    httpsOnly: true
  }
  dependsOn: [acrRoleAssignment]
}


// Outputs for main.bicep composition and further automation
output frontendAppName string = frontendApp.name
output frontendAppUrl string = 'https://${frontendApp.properties.defaultHostName}'
output frontendIdentityId string = frontendIdentity.id
