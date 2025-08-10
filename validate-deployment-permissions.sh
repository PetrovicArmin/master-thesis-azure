#!/bin/bash

# validate-deployment-permissions.sh
# Validira da li Service Principal ili User ima sve potrebne permisije za deployment
# MEAN stack infrastrukture uključujući monitoring komponente

set -e

echo "🔐 Validating Azure Deployment Permissions..."

# Boje za output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Parameters
SUBSCRIPTION_ID=${SUBSCRIPTION_ID:-$(az account show --query id -o tsv)}
RESOURCE_GROUP=${RESOURCE_GROUP:-"master-thesis-rg"}
PRINCIPAL_ID=${PRINCIPAL_ID:-$(az ad signed-in-user show --query id -o tsv)}
PRINCIPAL_TYPE=${PRINCIPAL_TYPE:-"User"}

echo -e "${BLUE}📊 Checking permissions for:${NC}"
echo -e "   Principal ID: $PRINCIPAL_ID"
echo -e "   Principal Type: $PRINCIPAL_TYPE"
echo -e "   Subscription: $SUBSCRIPTION_ID"
echo -e "   Resource Group: $RESOURCE_GROUP"

# 1. Check basic infrastructure permissions
echo -e "\n${YELLOW}🏗️  INFRASTRUCTURE PERMISSIONS${NC}"

CONTRIBUTOR=$(az role assignment list \
  --assignee $PRINCIPAL_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Contributor'].roleDefinitionName" -o tsv 2>/dev/null || echo "")

OWNER=$(az role assignment list \
  --assignee $PRINCIPAL_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Owner'].roleDefinitionName" -o tsv 2>/dev/null || echo "")

if [ -n "$CONTRIBUTOR" ] || [ -n "$OWNER" ]; then
  echo -e "${GREEN}✅ Basic Infrastructure: OK ($([ -n "$OWNER" ] && echo "Owner" || echo "Contributor"))${NC}"
  INFRA_OK=true
else
  echo -e "${RED}❌ Basic Infrastructure: MISSING (Need Contributor or Owner role)${NC}"
  INFRA_OK=false
fi

# 2. Check monitoring-specific permissions
echo -e "\n${YELLOW}📊 MONITORING PERMISSIONS${NC}"

MONITORING_CONTRIBUTOR=$(az role assignment list \
  --assignee $PRINCIPAL_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Monitoring Contributor'].roleDefinitionName" -o tsv 2>/dev/null || echo "")

LOG_ANALYTICS_CONTRIBUTOR=$(az role assignment list \
  --assignee $PRINCIPAL_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Log Analytics Contributor'].roleDefinitionName" -o tsv 2>/dev/null || echo "")

APP_INSIGHTS_CONTRIBUTOR=$(az role assignment list \
  --assignee $PRINCIPAL_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Application Insights Component Contributor'].roleDefinitionName" -o tsv 2>/dev/null || echo "")

# Check monitoring permissions
MONITORING_OK=true

if [ -n "$MONITORING_CONTRIBUTOR" ] || [ -n "$OWNER" ]; then
  echo -e "${GREEN}✅ Monitoring Contributor: OK${NC}"
else
  echo -e "${RED}❌ Monitoring Contributor: MISSING${NC}"
  MONITORING_OK=false
fi

if [ -n "$LOG_ANALYTICS_CONTRIBUTOR" ] || [ -n "$OWNER" ]; then
  echo -e "${GREEN}✅ Log Analytics Contributor: OK${NC}"
else
  echo -e "${RED}❌ Log Analytics Contributor: MISSING${NC}"
  MONITORING_OK=false
fi

if [ -n "$APP_INSIGHTS_CONTRIBUTOR" ] || [ -n "$OWNER" ]; then
  echo -e "${GREEN}✅ Application Insights Contributor: OK${NC}"
else
  echo -e "${RED}❌ Application Insights Contributor: MISSING${NC}"
  MONITORING_OK=false
fi

# 3. Check App Service permissions (for diagnostic settings)
echo -e "\n${YELLOW}🌐 APP SERVICE PERMISSIONS${NC}"

WEBSITE_CONTRIBUTOR=$(az role assignment list \
  --assignee $PRINCIPAL_ID \
  --scope "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP" \
  --query "[?roleDefinitionName=='Website Contributor'].roleDefinitionName" -o tsv 2>/dev/null || echo "")

if [ -n "$WEBSITE_CONTRIBUTOR" ] || [ -n "$CONTRIBUTOR" ] || [ -n "$OWNER" ]; then
  echo -e "${GREEN}✅ App Service Access: OK${NC}"
  APPSERVICE_OK=true
else
  echo -e "${RED}❌ App Service Access: MISSING (Need Website Contributor, Contributor, or Owner)${NC}"
  APPSERVICE_OK=false
fi

# 4. Check specific resource providers registration
echo -e "\n${YELLOW}🔧 RESOURCE PROVIDERS${NC}"

# Check if monitoring resource providers are registered
INSIGHTS_PROVIDER=$(az provider show --namespace Microsoft.Insights --query "registrationState" -o tsv 2>/dev/null || echo "NotRegistered")
OPERATIONAL_INSIGHTS_PROVIDER=$(az provider show --namespace Microsoft.OperationalInsights --query "registrationState" -o tsv 2>/dev/null || echo "NotRegistered")

if [ "$INSIGHTS_PROVIDER" = "Registered" ]; then
  echo -e "${GREEN}✅ Microsoft.Insights: Registered${NC}"
else
  echo -e "${YELLOW}⚠️  Microsoft.Insights: $INSIGHTS_PROVIDER${NC}"
  echo -e "   ${YELLOW}Run: az provider register --namespace Microsoft.Insights${NC}"
fi

if [ "$OPERATIONAL_INSIGHTS_PROVIDER" = "Registered" ]; then
  echo -e "${GREEN}✅ Microsoft.OperationalInsights: Registered${NC}"
else
  echo -e "${YELLOW}⚠️  Microsoft.OperationalInsights: $OPERATIONAL_INSIGHTS_PROVIDER${NC}"
  echo -e "   ${YELLOW}Run: az provider register --namespace Microsoft.OperationalInsights${NC}"
fi

# 5. Test actual permissions with dry-run
echo -e "\n${YELLOW}🧪 TESTING DEPLOYMENT CAPABILITIES${NC}"

# Test Log Analytics Workspace creation (dry run)
echo -e "   Testing Log Analytics Workspace creation..."
TEST_WORKSPACE_RESULT=$(az deployment group validate \
  --resource-group $RESOURCE_GROUP \
  --template-body '{
    "$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#",
    "contentVersion": "1.0.0.0",
    "resources": [
      {
        "type": "Microsoft.OperationalInsights/workspaces",
        "apiVersion": "2023-09-01",
        "name": "test-validation-workspace",
        "location": "westeurope",
        "properties": {
          "sku": { "name": "PerGB2018" }
        }
      }
    ]
  }' \
  --query "error" -o tsv 2>/dev/null || echo "ValidationError")

if [ "$TEST_WORKSPACE_RESULT" = "null" ] || [ -z "$TEST_WORKSPACE_RESULT" ]; then
  echo -e "${GREEN}   ✅ Log Analytics deployment: VALID${NC}"
else
  echo -e "${RED}   ❌ Log Analytics deployment: FAILED${NC}"
  echo -e "   Error: $TEST_WORKSPACE_RESULT"
fi

# 6. Summary and recommendations
echo -e "\n${BLUE}📋 PERMISSION SUMMARY${NC}"

OVERALL_OK=true

if [ "$INFRA_OK" = true ]; then
  echo -e "✅ ${GREEN}Infrastructure Deployment: READY${NC}"
else
  echo -e "❌ ${RED}Infrastructure Deployment: NOT READY${NC}"
  OVERALL_OK=false
fi

if [ "$MONITORING_OK" = true ]; then
  echo -e "✅ ${GREEN}Monitoring Deployment: READY${NC}"
else
  echo -e "❌ ${RED}Monitoring Deployment: NOT READY${NC}"
  OVERALL_OK=false
fi

if [ "$APPSERVICE_OK" = true ]; then
  echo -e "✅ ${GREEN}Diagnostic Settings: READY${NC}"
else
  echo -e "❌ ${RED}Diagnostic Settings: NOT READY${NC}"
  OVERALL_OK=false
fi

# 7. Fix recommendations
if [ "$OVERALL_OK" = false ]; then
  echo -e "\n${YELLOW}🔧 REQUIRED ACTIONS:${NC}"
  
  if [ "$INFRA_OK" = false ]; then
    echo -e "${YELLOW}Fix Infrastructure Permissions:${NC}"
    echo -e "az role assignment create \\"
    echo -e "  --assignee $PRINCIPAL_ID \\"
    echo -e "  --role \"Contributor\" \\"
    echo -e "  --scope \"/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP\""
  fi
  
  if [ "$MONITORING_OK" = false ]; then
    echo -e "\n${YELLOW}Fix Monitoring Permissions:${NC}"
    echo -e "az role assignment create --assignee $PRINCIPAL_ID --role \"Monitoring Contributor\" --scope \"/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP\""
    echo -e "az role assignment create --assignee $PRINCIPAL_ID --role \"Log Analytics Contributor\" --scope \"/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP\""
    echo -e "az role assignment create --assignee $PRINCIPAL_ID --role \"Application Insights Component Contributor\" --scope \"/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP\""
  fi
else
  echo -e "\n🎉 ${GREEN}ALL PERMISSIONS CONFIGURED CORRECTLY!${NC}"
  echo -e "✅ ${GREEN}Ready to deploy complete MEAN stack with monitoring!${NC}"
fi

exit $( [ "$OVERALL_OK" = true ] && echo 0 || echo 1 )
