// db.bicep
// Cosmos DB (MongoDB API) for MEAN stack, outputs all MongoDB env variables and writes them as secrets to Key Vault

@description('Cosmos DB account name')
param cosmosAccountName string = 'master-thesis-cosmosdb'
@description('Cosmos DB database name')
param dbName string = 'contact_db'
@description('MongoDB username')
param dbUser string = 'dbuser'
@description('MongoDB password')
@secure()
param dbPassword string
@description('Key Vault name for secret storage')
param keyVaultName string

@description('Object ID of the identity that will write secrets to Key Vault')
param accessObjectId string

@description('Database subnet ID for private endpoint')
param dbSubnetId string

@description('Location')
param location string = resourceGroup().location

// Grant Key Vault secrets set permission to the specified identity
resource kvAccess 'Microsoft.KeyVault/vaults/accessPolicies@2023-07-01' = {
  name: '${keyVaultName}/add'
  properties: {
    accessPolicies: [
      {
        tenantId: subscription().tenantId
        objectId: accessObjectId
        permissions: {
          secrets: [ 'get', 'list', 'set' ]
        }
      }
    ]
  }
}


// Cosmos DB MongoDB API always uses port 10255 for SSL (default, not configurable)
var dbPort = '10255'

// Cosmos DB account
resource cosmosdb 'Microsoft.DocumentDB/databaseAccounts@2023-04-15' = {
  name: cosmosAccountName
  location: location
  kind: 'MongoDB'
  properties: {
    databaseAccountOfferType: 'Standard'
    locations: [
      {
        locationName: location
        failoverPriority: 0
      }
    ]
    apiProperties: {
      serverVersion: '4.2'
    }
    enableFreeTier: true
    publicNetworkAccess: 'Disabled'  // 🔒 Private only access
    isVirtualNetworkFilterEnabled: true
  }
}

// MongoDB database
resource mongoDb 'Microsoft.DocumentDB/databaseAccounts/mongodbDatabases@2023-04-15' = {
  parent: cosmosdb
  name: dbName
  properties: {
    resource: {
      id: dbName
    }
    options: {}
  }
}

// Private Endpoint za Cosmos DB u dbSubnet
resource cosmosPrivateEndpoint 'Microsoft.Network/privateEndpoints@2023-05-01' = {
  name: '${cosmosAccountName}-pe'
  location: location
  properties: {
    subnet: {
      id: dbSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'cosmosdb-connection'
        properties: {
          privateLinkServiceId: cosmosdb.id
          groupIds: [ 'MongoDB' ]
        }
      }
    ]
  }
}

// Private DNS Zone za Cosmos DB MongoDB API
resource privateDnsZone 'Microsoft.Network/privateDnsZones@2020-06-01' = {
  name: 'privatelink.mongo.cosmos.azure.com'
  location: 'global'
}

// Link DNS zone sa VNet
resource privateDnsZoneLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = {
  name: 'cosmosdb-dns-link'
  parent: privateDnsZone
  location: 'global'
  properties: {
    registrationEnabled: false
    virtualNetwork: {
      id: split(dbSubnetId, '/subnets/')[0] // Extract VNet ID from subnet ID
    }
  }
}

// DNS Zone Group za automatic DNS registration
resource privateDnsZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-05-01' = {
  name: 'cosmosdb-dns-group'
  parent: cosmosPrivateEndpoint
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'cosmosdb-config'
        properties: {
          privateDnsZoneId: privateDnsZone.id
        }
      }
    ]
  }
}

// Output variables (matching the .env)
output MONGO_DB_USERNAME string = dbUser
output MONGO_DB_HOST string = cosmosdb.properties.documentEndpoint
output MONGO_DB_PORT string = dbPort
output MONGO_DB_DATABASE string = dbName
output MONGO_DB_PARAMETERS string = '?ssl=true&retrywrites=false&maxIdleTimeMS=120000&appName=@${cosmosAccountName}@'
output MONGO_INITDB_ROOT_USERNAME string = dbUser

// Write each variable as a secret to Key Vault (matching the .env)
resource kvSecretUser 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/mongo-db-username'
  properties: {
    value: dbUser
  }
}
resource kvSecretPass 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/mongo-db-password'
  properties: {
    value: dbPassword
  }
}
resource kvSecretUserRoot 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/mongo-initdb-root-username'
  properties: {
    value: dbUser
  }
}
resource kvSecretPassRoot 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/mongo-initdb-root-password'
  properties: {
    value: dbPassword
  }
}
resource kvSecretHost 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/mongo-db-host'
  properties: {
    value: cosmosdb.properties.documentEndpoint
  }
}
resource kvSecretPort 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/mongo-db-port'
  properties: {
    value: dbPort
  }
}
resource kvSecretDb 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/mongo-db-database'
  properties: {
    value: dbName
  }
}
resource kvSecretParams 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/mongo-db-parameters'
  properties: {
    value: '?ssl=true&retrywrites=false&maxIdleTimeMS=120000&appName=@${cosmosAccountName}@'
  }
}
