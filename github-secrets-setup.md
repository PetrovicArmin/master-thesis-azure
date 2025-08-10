# GitHub Secrets Configuration za MEAN Stack Azure Deployment

## Potrebni GitHub Secrets

Dodajte sledeće secrets u Settings > Secrets and variables > Actions:

### 🔐 Azure Authentication
```
AZURE_CREDENTIALS
```
JSON output iz `az ad sp create-for-rbac` komande:
```json
{
  "clientId": "xxx-xxx-xxx",
  "clientSecret": "xxx-xxx-xxx", 
  "subscriptionId": "xxx-xxx-xxx",
  "tenantId": "xxx-xxx-xxx"
}
```

### 🏗️ Azure Resources
```
AZURE_SUBSCRIPTION_ID     # Azure subscription ID
AZURE_RESOURCE_GROUP      # Resource group name (e.g., "mean-app-rg")
AZURE_LOCATION           # Azure region (e.g., "West Europe")
```

### 🐳 Container Registry
```
ACR_NAME                 # ACR name (e.g., "meanacr")
ACR_LOGIN_SERVER         # ACR login server (e.g., "meanacr.azurecr.io")
```

### 🔑 Application Secrets
```
DB_PASSWORD              # MongoDB/Cosmos DB password
API_URL                  # Frontend API URL (optional, defaults to "/api")
```

## GitHub Environments (Advanced)

Za production deployment, možete kreirati GitHub Environment:

1. Repository Settings > Environments
2. Kreiraj "production" environment
3. Dodaj protection rules:
   - Required reviewers
   - Wait timer
   - Deployment branches (main only)

## Repository Variables (Public info)

Umesto secrets, public informacije možete staviti kao Variables:

```
DOCKER_PLATFORM         # linux/amd64
DEFAULT_NODE_VERSION     # 22-alpine
```

## Workflow Permissions

Repository Settings > Actions > General > Workflow permissions:
- ✅ Read and write permissions
- ✅ Allow GitHub Actions to create and approve pull requests

## Branch Protection Rules

Settings > Branches > Add rule for "main":
- ✅ Require pull request reviews
- ✅ Require status checks to pass
- ✅ Require branches to be up to date
- ✅ Require conversation resolution before merging
