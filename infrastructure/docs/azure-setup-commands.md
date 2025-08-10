# Azure Setup Commands za GitHub Actions

## 1. Kreiranje Service Principal-a za GitHub Actions

```bash
# Kreiraj Service Principal sa Contributor role na subscription level
az ad sp create-for-rbac \
  --name "github-actions-mean-app" \
  --role contributor \
  --scopes /subscriptions/YOUR_SUBSCRIPTION_ID \
  --sdk-auth

# Output će biti JSON koji kopirate u GitHub Secret AZURE_CREDENTIALS
```

## 2. Potrebni GitHub Secrets

Dodajte sledeće secrets u GitHub repository settings:

- `AZURE_CREDENTIALS` - JSON output iz prethodne komande
- `AZURE_SUBSCRIPTION_ID` - Vaš Azure subscription ID
- `AZURE_RESOURCE_GROUP` - Ime resource group gde je ACR
- `ACR_NAME` - Ime vašeg ACR-a (npr. "meanacr")
- `ACR_LOGIN_SERVER` - ACR login server (npr. "meanacr.azurecr.io")

## 3. ACR Permissions

```bash
# Dodeli ACR push/pull permissions Service Principal-u
az role assignment create \
  --assignee YOUR_SERVICE_PRINCIPAL_CLIENT_ID \
  --role "AcrPush" \
  --scope /subscriptions/YOUR_SUBSCRIPTION_ID/resourceGroups/YOUR_RESOURCE_GROUP/providers/Microsoft.ContainerRegistry/registries/meanacr
```

## 4. Provera postojećeg ACR-a

```bash
# Lista svih ACR-ova u subscription
az acr list --query "[].{Name:name, LoginServer:loginServer, Location:location}" --output table

# Specifičan ACR info
az acr show --name meanacr --query "{LoginServer:loginServer, Id:id}" --output table
```
