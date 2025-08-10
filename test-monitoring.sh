#!/bin/bash

# test-monitoring.sh
# Skripta za testiranje monitoring infrastrukture
# Validira da li su svi monitoring komponenti ispravno deployovani

set -e

echo "🔍 Testing Monitoring Infrastructure..."

# Boje za output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Varijable
RESOURCE_GROUP=${RESOURCE_GROUP:-"master-thesis-rg"}
APP_INSIGHTS_NAME=${APP_INSIGHTS_NAME:-"mean-app-insights-dev"}
LOG_ANALYTICS_NAME=${LOG_ANALYTICS_NAME:-"mean-app-logs-dev"}
ACTION_GROUP_NAME=${ACTION_GROUP_NAME:-"mean-app-alerts-dev"}

echo -e "${YELLOW}📊 Checking monitoring resources in Resource Group: $RESOURCE_GROUP${NC}"

# 1. Provjeri da li postoji Log Analytics Workspace
echo -e "\n1️⃣ Testing Log Analytics Workspace..."
LOG_ANALYTICS_EXISTS=$(az monitor log-analytics workspace show \
  --resource-group $RESOURCE_GROUP \
  --workspace-name $LOG_ANALYTICS_NAME \
  --query "name" -o tsv 2>/dev/null || echo "")

if [ -n "$LOG_ANALYTICS_EXISTS" ]; then
  echo -e "${GREEN}✅ Log Analytics Workspace exists: $LOG_ANALYTICS_EXISTS${NC}"
  
  # Provjeri retention policy
  RETENTION=$(az monitor log-analytics workspace show \
    --resource-group $RESOURCE_GROUP \
    --workspace-name $LOG_ANALYTICS_NAME \
    --query "retentionInDays" -o tsv)
  echo -e "${GREEN}   📅 Retention period: $RETENTION days${NC}"
else
  echo -e "${RED}❌ Log Analytics Workspace not found${NC}"
  exit 1
fi

# 2. Provjeri da li postoji Application Insights
echo -e "\n2️⃣ Testing Application Insights..."
APP_INSIGHTS_EXISTS=$(az monitor app-insights component show \
  --resource-group $RESOURCE_GROUP \
  --app $APP_INSIGHTS_NAME \
  --query "name" -o tsv 2>/dev/null || echo "")

if [ -n "$APP_INSIGHTS_EXISTS" ]; then
  echo -e "${GREEN}✅ Application Insights exists: $APP_INSIGHTS_EXISTS${NC}"
  
  # Dobij connection string
  CONNECTION_STRING=$(az monitor app-insights component show \
    --resource-group $RESOURCE_GROUP \
    --app $APP_INSIGHTS_NAME \
    --query "connectionString" -o tsv)
  echo -e "${GREEN}   🔗 Connection String configured${NC}"
  
  # Provjeri da li je povezan sa Log Analytics
  WORKSPACE_ID=$(az monitor app-insights component show \
    --resource-group $RESOURCE_GROUP \
    --app $APP_INSIGHTS_NAME \
    --query "workspaceResourceId" -o tsv)
  if [ -n "$WORKSPACE_ID" ]; then
    echo -e "${GREEN}   🔗 Connected to Log Analytics Workspace${NC}"
  else
    echo -e "${YELLOW}   ⚠️  Not connected to Log Analytics Workspace${NC}"
  fi
else
  echo -e "${RED}❌ Application Insights not found${NC}"
  exit 1
fi

# 3. Provjeri Action Groups
echo -e "\n3️⃣ Testing Action Groups..."
ACTION_GROUP_EXISTS=$(az monitor action-group show \
  --resource-group $RESOURCE_GROUP \
  --name $ACTION_GROUP_NAME \
  --query "name" -o tsv 2>/dev/null || echo "")

if [ -n "$ACTION_GROUP_EXISTS" ]; then
  echo -e "${GREEN}✅ Action Group exists: $ACTION_GROUP_EXISTS${NC}"
  
  # Provjeri email receivers
  EMAIL_COUNT=$(az monitor action-group show \
    --resource-group $RESOURCE_GROUP \
    --name $ACTION_GROUP_NAME \
    --query "length(emailReceivers)" -o tsv)
  echo -e "${GREEN}   📧 Email receivers configured: $EMAIL_COUNT${NC}"
else
  echo -e "${YELLOW}⚠️  Action Group not found (might be conditional on email addresses)${NC}"
fi

# 4. Provjeri Metric Alerts
echo -e "\n4️⃣ Testing Metric Alerts..."
ALERT_COUNT=$(az monitor metrics alert list \
  --resource-group $RESOURCE_GROUP \
  --query "length(@)" -o tsv)

if [ $ALERT_COUNT -gt 0 ]; then
  echo -e "${GREEN}✅ Metric Alerts configured: $ALERT_COUNT alerts${NC}"
  
  # Lista alert naziva
  az monitor metrics alert list \
    --resource-group $RESOURCE_GROUP \
    --query "[].{Name:name, Enabled:enabled, Severity:severity}" \
    --output table
else
  echo -e "${RED}❌ No Metric Alerts found${NC}"
fi

# 5. Provjeri Query-based Alerts
echo -e "\n5️⃣ Testing Query-based Alerts..."
QUERY_ALERT_COUNT=$(az monitor scheduled-query list \
  --resource-group $RESOURCE_GROUP \
  --query "length(@)" -o tsv)

if [ $QUERY_ALERT_COUNT -gt 0 ]; then
  echo -e "${GREEN}✅ Query-based Alerts configured: $QUERY_ALERT_COUNT alerts${NC}"
else
  echo -e "${YELLOW}⚠️  No Query-based Alerts found${NC}"
fi

# 6. Provjeri Workbooks/Dashboards
echo -e "\n6️⃣ Testing Workbooks..."
WORKBOOK_COUNT=$(az monitor app-insights workbook list \
  --resource-group $RESOURCE_GROUP \
  --query "length(@)" -o tsv 2>/dev/null || echo "0")

if [ $WORKBOOK_COUNT -gt 0 ]; then
  echo -e "${GREEN}✅ Workbooks configured: $WORKBOOK_COUNT workbooks${NC}"
else
  echo -e "${YELLOW}⚠️  No Workbooks found${NC}"
fi

# 7. Test Log Analytics Query
echo -e "\n7️⃣ Testing Log Analytics Connectivity..."
# Osnovni test query
QUERY_RESULT=$(az monitor log-analytics query \
  --workspace $LOG_ANALYTICS_NAME \
  --analytics-query "Heartbeat | limit 1" \
  --query "tables[0].rows" -o tsv 2>/dev/null || echo "")

if [ -n "$QUERY_RESULT" ]; then
  echo -e "${GREEN}✅ Log Analytics query successful${NC}"
else
  echo -e "${YELLOW}⚠️  Log Analytics query returned no results (expected for new deployment)${NC}"
fi

# 8. Provjeri diagnostic settings na App Services
echo -e "\n8️⃣ Testing Diagnostic Settings..."
BACKEND_APP_NAME=${BACKEND_APP_NAME:-"mean-backend-app"}
FRONTEND_APP_NAME=${FRONTEND_APP_NAME:-"mean-frontend-app"}

for APP_NAME in $BACKEND_APP_NAME $FRONTEND_APP_NAME; do
  DIAGNOSTIC_EXISTS=$(az monitor diagnostic-settings list \
    --resource "/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.Web/sites/$APP_NAME" \
    --query "length(@)" -o tsv 2>/dev/null || echo "0")
  
  if [ $DIAGNOSTIC_EXISTS -gt 0 ]; then
    echo -e "${GREEN}✅ Diagnostic settings configured for $APP_NAME${NC}"
  else
    echo -e "${YELLOW}⚠️  No diagnostic settings found for $APP_NAME${NC}"
  fi
done

# 9. Test Application Insights API
echo -e "\n9️⃣ Testing Application Insights API..."
INSTRUMENTATION_KEY=$(az monitor app-insights component show \
  --resource-group $RESOURCE_GROUP \
  --app $APP_INSIGHTS_NAME \
  --query "instrumentationKey" -o tsv)

if [ -n "$INSTRUMENTATION_KEY" ]; then
  echo -e "${GREEN}✅ Application Insights API key available${NC}"
  echo -e "${GREEN}   🔑 Instrumentation Key: ${INSTRUMENTATION_KEY:0:8}...${NC}"
else
  echo -e "${RED}❌ Application Insights API key not found${NC}"
fi

# 10. Summary
echo -e "\n📋 ${GREEN}MONITORING TEST SUMMARY${NC}"
echo -e "✅ Log Analytics Workspace: ${GREEN}OK${NC}"
echo -e "✅ Application Insights: ${GREEN}OK${NC}"
echo -e "✅ Metric Alerts: ${GREEN}$ALERT_COUNT configured${NC}"
echo -e "✅ Query Alerts: ${GREEN}$QUERY_ALERT_COUNT configured${NC}"
echo -e "✅ Action Groups: ${GREEN}$([ -n "$ACTION_GROUP_EXISTS" ] && echo "OK" || echo "Conditional")${NC}"

echo -e "\n🎉 ${GREEN}Monitoring infrastructure test completed!${NC}"
echo -e "🔗 Access Application Insights: https://portal.azure.com/#@/resource/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RESOURCE_GROUP/providers/microsoft.insights/components/$APP_INSIGHTS_NAME"
echo -e "📊 Access Log Analytics: https://portal.azure.com/#@/resource/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.OperationalInsights/workspaces/$LOG_ANALYTICS_NAME"
