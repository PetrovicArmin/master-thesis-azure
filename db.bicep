// db.bicep
// Cosmos DB (MongoDB API) for MEAN stack, outputs all MongoDB env variables and writes them as secrets to Key Vault

@description('Cosmos DB account name')
param cosmosAccountName string = 'mean-cosmosdb'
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

// Grant Key Vault secrets set permission to the specified identity
resource kvAccess 'Microsoft.KeyVault/vaults/accessPolicies@2023-07-01' = {
  name: keyVaultName
  properties: {
    accessPolicies: [
      {
        tenantId: subscription().tenantId
        objectId: accessObjectId
        permissions: {
          secrets: [ 'set' ]
        }
      }
    ]
  }
}
@description('Location')
param location string = resourceGroup().location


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
  }
}

// MongoDB database
resource mongoDb 'Microsoft.DocumentDB/databaseAccounts/mongodbDatabases@2023-04-15' = {
  name: '${cosmosdb.name}-${dbName}'
  properties: {
    resource: {
      id: dbName
    }
    options: {}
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
  name: '${keyVaultName}/MONGO_DB_USERNAME'
  properties: {
    value: dbUser
  }
}
resource kvSecretPass 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/MONGO_DB_PASSWORD'
  properties: {
    value: dbPassword
  }
}
resource kvSecretUserRoot 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/MONGO_INITDB_ROOT_USERNAME'
  properties: {
    value: dbUser
  }
}
resource kvSecretPassRoot 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/MONGO_INITDB_ROOT_PASSWORD'
  properties: {
    value: dbPassword
  }
}
resource kvSecretHost 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/MONGO_DB_HOST'
  properties: {
    value: cosmosdb.properties.documentEndpoint
  }
}
resource kvSecretPort 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/MONGO_DB_PORT'
  properties: {
    value: dbPort
  }
}
resource kvSecretDb 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/MONGO_DB_DATABASE'
  properties: {
    value: dbName
  }
}
resource kvSecretParams 'Microsoft.KeyVault/vaults/secrets@2024-04-01-preview' = {
  name: '${keyVaultName}/MONGO_DB_PARAMETERS'
  properties: {
    value: '?ssl=true&retrywrites=false&maxIdleTimeMS=120000&appName=@${cosmosAccountName}@'
  }
}
