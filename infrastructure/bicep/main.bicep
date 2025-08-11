// main.bicep
// Glavni Bicep fajl za deployment kompletne MEAN infrastrukture na Azure
// Učitava sve module: network, keyvault, acr, db, backend, frontend, appgw
// Jasno povezuje sve zavisnosti i parametre



@description('Lokacija (region) za sve resurse')
param location string = resourceGroup().location

@secure()
@description('Lozinka za bazu (secure parametar, koristi npr. GitHub Secret ili param datoteku)')
param dbPassword string



// 0. Managed Identity za deployment (za pisanje sekreta u Key Vault iz db.bicep)
module deployerIdentity './modules/identity/deployer-identity.bicep' = {
  name: 'deployer-identity'
  params: {
    location: location
    identityName: 'mean-deployer-identity'
  }
}

// 1. Mreža (VNet, subnetovi, NSG-ovi)
module network './modules/network/network.bicep' = {
  name: 'network'
  params: {
    location: location
    vnetAddressPrefix: '10.10.0.0/16'
    appSubnetPrefix: '10.10.1.0/24'
    dbSubnetPrefix: '10.10.2.0/24'
    publicSubnetPrefix: '10.10.10.0/24'
    vnetName: 'mean-vnet'
    appSubnetName: 'app-subnet'
    dbSubnetName: 'db-subnet'
    publicSubnetName: 'public-subnet'
    privateEndpointSubnetPrefix: '10.10.3.0/24'
    privateEndpointSubnetName: 'private-endpoint-subnet'
  }
}

// 2. Azure Container Registry (ACR)
module acr './modules/storage/acr.bicep' = {
  name: 'acr'
  params: {
    location: location
    acrName: 'meanacr'
    sku: 'Standard'
  }
}

// 3. Key Vault (prvo bez access policy, policy dodajemo kasnije iz backend/frontend modula)
module keyvault './modules/storage/keyvault.bicep' = {
  name: 'keyvault'
  params: {
    keyVaultName: 'mean-keyvault'
    location: location
  }
}

// 4. Baza (Cosmos DB/MongoDB, piše sekrete u Key Vault)
module db './modules/data/db.bicep' = {
  name: 'db'
  params: {
    cosmosAccountName: 'master-thesis-cosmosdb'
    dbName: 'contact_db'
    dbUser: 'dbuser'
    dbPassword: dbPassword
    keyVaultName: keyvault.outputs.keyVaultName
    accessObjectId: deployerIdentity.outputs.principalId
    dbSubnetId: network.outputs.dbSubnetId
    location: location
  }
}

// Backend identity (user-assigned managed identity for backend app)
module backendIdentity './applications/backend/backend-identity.bicep' = {
  name: 'backend-identity'
  params: {
    backendAppName: 'mean-backend-app'
    location: location
  }
}

// 5. Backend (App Service za Express, koristi ACR, Key Vault, VNet, Private Endpoint)
var sharedAppServicePlanName = 'mean-backend-plan'

module backend './applications/backend/backend.bicep' = {
  name: 'backend'
  params: {
    backendAppName: 'mean-backend-app'
    location: location
    appServicePlanName: sharedAppServicePlanName
    acrLoginServer: acr.outputs.acrLoginServer
    acrImageName: 'backend:latest'
    acrResourceId: acr.outputs.acrResourceId
    keyVaultName: keyvault.outputs.keyVaultName
    envSecretNames: [
      { key: 'id-project', value: 'ID_PROJECT' }
      { key: 'base-href', value: 'BASE_HREF' }
      { key: 'PORT', value: 'PORT' }
      { key: 'node-env', value: 'NODE_ENV' }
      { key: 'SECRET', value: 'SECRET' }
      { key: 'mongo-db-username', value: 'MONGO_DB_USERNAME' }
      { key: 'mongo-db-password', value: 'MONGO_DB_PASSWORD' }
      { key: 'mongo-db-host', value: 'MONGO_DB_HOST' }
      { key: 'mongo-db-port', value: 'MONGO_DB_PORT' }
      { key: 'mongo-db-database', value: 'MONGO_DB_DATABASE' }
      { key: 'mongo-db-parameters', value: 'MONGO_DB_PARAMETERS' }
      { key: 'mongo-initdb-root-username', value: 'MONGO_INITDB_ROOT_USERNAME' }
      { key: 'mongo-initdb-root-password', value: 'MONGO_INITDB_ROOT_PASSWORD' }
    ]
    appSubnetId: network.outputs.appSubnetId
    backendIdentity: backendIdentity.outputs.backendIdentity
    privateEndpointSubnetId: network.outputs.privateEndpointSubnetId
  }
}

// Frontend identity (user-assigned managed identity for frontend app)
module frontendIdentity './applications/frontend/frontend-identity.bicep' = {
  name: 'frontend-identity'
  params: {
    frontendAppName: 'mean-frontend-app'
    location: location
  }
}

// 6. Frontend (App Service za Angular, koristi ACR, Key Vault, javni pristup)
module frontend './applications/frontend/frontend.bicep' = {
  name: 'frontend'
  params: {
    frontendAppName: 'mean-frontend-app'
    location: location
    appServicePlanName: 'mean-frontend-plan'
    acrLoginServer: acr.outputs.acrLoginServer
    acrImageName: 'frontend:latest'
    acrResourceId: acr.outputs.acrResourceId
    keyVaultName: keyvault.outputs.keyVaultName
    envSecretNames: [
      { key: 'api-url', value: 'API_URL' }
      { key: 'id-project', value: 'ID_PROJECT' }
      { key: 'base-href', value: 'BASE_HREF' }
      { key: 'PORT', value: 'PORT' }
      { key: 'node-env', value: 'NODE_ENV' }
      { key: 'SECRET', value: 'SECRET' }
    ]
    apiGatewayUrl: 'https://${appgw.outputs.appGwPublicIp}'
    frontendIdentity: frontendIdentity.outputs.frontendIdentity
  }
}

// 7. Application Gateway (WAF, public IP, backend pool sa backend FQDN)
@description('SKU za Application Gateway (npr. WAF_v2, Standard_v2)')
param appGwSkuName string = 'Standard_v2'

module appgw './modules/network/appgw.bicep' = {
  name: 'appgw'
  params: {
    location: location
    appGwName: 'mean-appgw'
    publicSubnetId: network.outputs.publicSubnetId
    backendAddresses: [backend.outputs.backendAppFqdn]
    publicIpName: 'mean-appgw-pip'
    skuName: appGwSkuName
  }
}

// 8. Shared Monitoring - Log Analytics, Application Insights, Action Groups
@description('Email adrese za alert notifikacije')
param alertEmailAddresses array = []

module sharedMonitoring './modules/monitoring/shared-monitoring.bicep' = {
  name: 'shared-monitoring'
  params: {
    location: location
    applicationName: 'mean-app'
    environment: 'dev'
    logRetentionDays: 30
    alertEmailAddresses: alertEmailAddresses
  }
}

// 9. Backend App-Specific Monitoring - Alerts i Workbooks za backend
module backendMonitoring './modules/monitoring/app-monitoring.bicep' = {
  name: 'backend-monitoring'
  params: {
    location: location
    appName: 'mean-backend'
    appType: 'backend'
    environment: 'dev'
    appServiceName: backend.outputs.backendAppName
    applicationInsightsId: sharedMonitoring.outputs.applicationInsightsId
    actionGroupId: sharedMonitoring.outputs.actionGroupId
    alertThresholds: {
      cpuPercentage: 80        // Backend može da handle više load-a
      memoryPercentage: 85
      responseTimeSeconds: 3   // Backend treba da bude brži
      http5xxCount: 3          // Strožiji threshold za API errors
    }
  }
}

// 10. Frontend App-Specific Monitoring - Alerts i Workbooks za frontend  
module frontendMonitoring './modules/monitoring/app-monitoring.bicep' = {
  name: 'frontend-monitoring'
  params: {
    location: location
    appName: 'mean-frontend'
    appType: 'frontend'
    environment: 'dev'
    appServiceName: frontend.outputs.frontendAppName
    applicationInsightsId: sharedMonitoring.outputs.applicationInsightsId
    actionGroupId: sharedMonitoring.outputs.actionGroupId
    alertThresholds: {
      cpuPercentage: 70        // Frontend je manje CPU intensive
      memoryPercentage: 80
      responseTimeSeconds: 5   // Static content može biti sporiji
      http5xxCount: 5          // Tolerantan na CDN errors
    }
  }
}

// 11. Diagnostic Settings za Backend App Service
module backendDiagnostics './modules/monitoring/diagnostic-settings.bicep' = {
  name: 'backend-diagnostics'
  params: {
    logAnalyticsWorkspaceId: sharedMonitoring.outputs.logAnalyticsWorkspaceId
    appServiceName: backend.outputs.backendAppName
    logRetentionDays: 30
  }
}

// 12. Diagnostic Settings za Frontend App Service
module frontendDiagnostics './modules/monitoring/diagnostic-settings.bicep' = {
  name: 'frontend-diagnostics'
  params: {
    logAnalyticsWorkspaceId: sharedMonitoring.outputs.logAnalyticsWorkspaceId
    appServiceName: frontend.outputs.frontendAppName
    logRetentionDays: 30
  }
}

// Komentari i objašnjenje:
// - Prvo se kreira mreža, ACR i Key Vault (osnovni resursi)
// - Baza piše sekrete u Key Vault
// - Backend i frontend koriste ACR za image, Key Vault za sekrete, i subnetove iz mreže
// - Backend je privatan, dostupan samo iz VNet-a (preko App Gateway-a)
// - Application Gateway rutira saobraćaj na backend preko privatnog FQDN-a
// - Frontend koristi API_URL koji pokazuje na Application Gateway
// - Monitoring omogućava praćenje performansi, grešaka, i health check-ova
// - Diagnostic settings šalju logove u Log Analytics za analizu
// - Svi outputi su povezani preko output parametara modula
// - dependsOn osigurava pravilan redoslijed (npr. frontend čeka da se appgw kreira)

// DODATNO: Ako želiš da parametri (npr. image tagovi, korisnička imena, lozinke) budu dinamički, možeš ih proslediti kao parametre main.bicep fajlu ili koristiti param datoteke.

// Ovaj main.bicep je osnova za deployment cijele infrastrukture i spreman je za kasniju CI/CD automatizaciju.

// Outputs za monitoring komponente
output logAnalyticsWorkspaceId string = sharedMonitoring.outputs.logAnalyticsWorkspaceId
output applicationInsightsConnectionString string = sharedMonitoring.outputs.applicationInsightsConnectionString
output applicationInsightsInstrumentationKey string = sharedMonitoring.outputs.applicationInsightsInstrumentationKey
output globalMonitoringDashboardId string = sharedMonitoring.outputs.globalWorkbookId
output backendMonitoringDashboardId string = backendMonitoring.outputs.appWorkbookId
output frontendMonitoringDashboardId string = frontendMonitoring.outputs.appWorkbookId
