// acr.bicep
// Azure Container Registry (ACR) for storing Docker images for backend and frontend
// Outputs login server and resource id for use in other modules

@description('Name of the Azure Container Registry')
param acrName string = 'meanacr'

@description('Location for the ACR')
param location string = resourceGroup().location

@description('SKU for the ACR (Basic, Standard, Premium)')
param sku string = 'Standard'

@description('Enable zone redundancy for ACR (only for Premium SKU)')
param zoneRedundancy bool = false

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: acrName
  location: location
  sku: {
    name: sku
  }
  properties: {
    adminUserEnabled: false // Enable only if you want to use admin credentials (not recommended for production)
    publicNetworkAccess: 'Enabled' // You can restrict later if needed
    networkRuleBypassOptions: 'AzureServices' // Allow Azure services to access the registry
    policies: {
      retentionPolicy: {
        status: 'enabled'
        days: 30 // Keep images for 30 days
      }
      trustPolicy: {
        status: 'disabled' // Enable for content trust if needed
        type: 'Notary'
      }
    }
    encryption: {
      status: 'disabled' // Enable customer-managed keys if needed
    }
    dataEndpointEnabled: false // Enable for better performance with large images
    zoneRedundancy: zoneRedundancy ? 'Enabled' : 'Disabled' // Only for Premium SKU
  }
}

output acrLoginServer string = acr.properties.loginServer
output acrResourceId string = acr.id
