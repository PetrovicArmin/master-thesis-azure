# Azure Permissions za Monitoring Infrastructure

## 🔐 Potrebne Permisije za Deployment

Kada deploy-ujete monitoring infrastrukturu kroz `main.bicep`, trebaju vam specifične permisije za kreiranje monitoring i diagnostic settings resursa.

## 📊 **Service Principal Permissions** (za CI/CD)

### 1. **Osnovne Role za Monitoring Resources**

```bash
# Contributor role za kreiranje osnovnih monitoring resursa
az role assignment create \
  --assignee $SERVICE_PRINCIPAL_ID \
  --role "Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"

# Monitoring Contributor - specifična role za monitoring
az role assignment create \
  --assignee $SERVICE_PRINCIPAL_ID \
  --role "Monitoring Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"
```

### 2. **Specifične Roles za Advanced Features**

```bash
# Log Analytics Contributor - za Log Analytics Workspace
az role assignment create \
  --assignee $SERVICE_PRINCIPAL_ID \
  --role "Log Analytics Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"

# Application Insights Component Contributor
az role assignment create \
  --assignee $SERVICE_PRINCIPAL_ID \
  --role "Application Insights Component Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"
```

## 🎯 **Resource-Specific Permissions**

### **Monitoring Resources (`shared-monitoring.bicep` i `app-monitoring.bicep`)**

| Resource Type | Required Permission | Purpose |
|---------------|-------------------|---------|
| `Microsoft.OperationalInsights/workspaces` | **Log Analytics Contributor** | Kreiranje Log Analytics Workspace |
| `Microsoft.Insights/components` | **Application Insights Component Contributor** | Kreiranje Application Insights |
| `Microsoft.Insights/actionGroups` | **Monitoring Contributor** | Kreiranje Action Groups za alerts |
| `Microsoft.Insights/metricAlerts` | **Monitoring Contributor** | Kreiranje metric alerts |
| `Microsoft.Insights/scheduledQueryRules` | **Monitoring Contributor** | Kreiranje query-based alerts |
| `Microsoft.Insights/workbooks` | **Monitoring Contributor** | Kreiranje custom dashboards |

### **Diagnostic Settings (`diagnostic-settings.bicep`)**

| Resource Type | Required Permission | Purpose |
|---------------|-------------------|---------|
| `Microsoft.Insights/diagnosticSettings` | **Monitoring Contributor** | Kreiranje diagnostic settings |
| **Target Resource** (App Service) | **Contributor** ili **Website Contributor** | Pristup App Service za attachment |

## ⚙️ **Setup Commands za CI/CD**

### 1. **GitHub Actions Service Principal Setup**

```bash
# Kreiranje Service Principal-a
SERVICE_PRINCIPAL=$(az ad sp create-for-rbac \
  --name "github-actions-monitoring" \
  --role "Contributor" \
  --scopes "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --sdk-auth)

# Dobijanje Service Principal ID
SP_ID=$(echo $SERVICE_PRINCIPAL | jq -r '.clientId')

# Dodavanje monitoring-specific roles
az role assignment create \
  --assignee $SP_ID \
  --role "Monitoring Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"

az role assignment create \
  --assignee $SP_ID \
  --role "Log Analytics Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"

az role assignment create \
  --assignee $SP_ID \
  --role "Application Insights Component Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"
```

### 2. **User Account Permissions (za Manual Deployment)**

```bash
# Za vašu user account
USER_ID=$(az ad signed-in-user show --query id -o tsv)

az role assignment create \
  --assignee $USER_ID \
  --role "Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"

az role assignment create \
  --assignee $USER_ID \
  --role "Monitoring Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"
```

## 🚨 **Common Permission Issues**

### 1. **Greška: "Insufficient privileges to complete the operation"**

```bash
# Problem: Nema Monitoring Contributor role
# Solution:
az role assignment create \
  --assignee $PRINCIPAL_ID \
  --role "Monitoring Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"
```

### 2. **Greška: "Cannot create diagnostic settings"**

```bash
# Problem: Nema pristup target resource (App Service)
# Solution:
az role assignment create \
  --assignee $PRINCIPAL_ID \
  --role "Website Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.Web/sites/$APP_SERVICE_NAME"
```

### 3. **Greška: "Cannot create Log Analytics workspace"**

```bash
# Problem: Nema Log Analytics Contributor role
# Solution:
az role assignment create \
  --assignee $PRINCIPAL_ID \
  --role "Log Analytics Contributor" \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP"
```

## 📋 **Permission Validation Script**

```bash
#!/bin/bash
# validate-monitoring-permissions.sh

PRINCIPAL_ID=$1
SUBSCRIPTION_ID=$2
RESOURCE_GROUP=$3

echo "🔍 Validating monitoring permissions for Principal ID: $PRINCIPAL_ID"

# Check Contributor role
CONTRIBUTOR=$(az role assignment list \
  --assignee $PRINCIPAL_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Contributor'].roleDefinitionName" -o tsv)

# Check Monitoring Contributor role  
MONITORING=$(az role assignment list \
  --assignee $PRINCIPAL_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Monitoring Contributor'].roleDefinitionName" -o tsv)

# Check Log Analytics Contributor role
LOG_ANALYTICS=$(az role assignment list \
  --assignee $PRINCIPAL_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Log Analytics Contributor'].roleDefinitionName" -o tsv)

echo "✅ Contributor: $([ -n "$CONTRIBUTOR" ] && echo "YES" || echo "NO")"
echo "✅ Monitoring Contributor: $([ -n "$MONITORING" ] && echo "YES" || echo "NO")"
echo "✅ Log Analytics Contributor: $([ -n "$LOG_ANALYTICS" ] && echo "YES" || echo "NO")"

if [ -n "$CONTRIBUTOR" ] && [ -n "$MONITORING" ] && [ -n "$LOG_ANALYTICS" ]; then
  echo "🎉 All required permissions are configured!"
  exit 0
else
  echo "❌ Missing required permissions for monitoring deployment"
  exit 1
fi
```

## 🔐 **Minimum Required Roles Summary**

### **Za kompletnu monitoring infrastrukturu trebaju**:

1. ✅ **Contributor** - osnovni resources (App Services, Key Vault, itd.)
2. ✅ **Monitoring Contributor** - alerts, action groups, workbooks
3. ✅ **Log Analytics Contributor** - Log Analytics workspace
4. ✅ **Application Insights Component Contributor** - Application Insights

### **GitHub Secrets za CI/CD**:

```yaml
# U GitHub repository secrets
AZURE_CREDENTIALS: |
  {
    "clientId": "xxx",
    "clientSecret": "xxx", 
    "subscriptionId": "xxx",
    "tenantId": "xxx"
  }
```

## 🎯 **Best Practices**

### 1. **Principle of Least Privilege**
```bash
# Umesto Owner role, koristi specifične roles
# ❌ Bad
az role assignment create --role "Owner"

# ✅ Good  
az role assignment create --role "Monitoring Contributor"
az role assignment create --role "Log Analytics Contributor"
```

### 2. **Resource-Scoped Permissions**
```bash
# Scope na Resource Group level umesto Subscription level
--scope "/subscriptions/$SUB_ID/resourceGroups/$RG_NAME"
```

### 3. **Separate Service Principals**
```bash
# Različiti SP za različite funkcije
"github-actions-infrastructure"  # osnovni resources
"github-actions-monitoring"      # monitoring resources
"github-actions-security"        # security resources
```

Ovaj pristup osigurava da imate sve potrebne permisije za uspešan deployment monitoring infrastrukture! 🔒
