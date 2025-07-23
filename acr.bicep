// acr.bicep
// Azure Container Registry (ACR) for storing Docker images for backend and frontend
// Outputs login server and resource id for use in other modules

@description('Name of the Azure Container Registry')
param acrName string = 'meanacr'

@description('Location for the ACR')
param location string = resourceGroup().location

@description('SKU for the ACR (Basic, Standard, Premium)')
param sku string = 'Standard'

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
  }
}

output acrLoginServer string = acr.properties.loginServer
output acrResourceId string = acr.id
