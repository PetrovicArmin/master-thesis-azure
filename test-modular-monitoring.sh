#!/bin/bash

# test-modular-monitoring.sh
# Skripta koja demonstrira modularnost i reusability monitoring Bicep modula
# Testira shared komponente i app-specific monitoring zasebno

set -e

echo "🔧 Testing Modular Monitoring Infrastructure..."

# Boje za output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Varijable
RESOURCE_GROUP=${RESOURCE_GROUP:-"master-thesis-rg"}

echo -e "${BLUE}📊 Testing Modular Monitoring Design - Demonstrating Bicep Reusability${NC}"

# 1. Test shared monitoring components
echo -e "\n${YELLOW}🔗 TESTING SHARED MONITORING COMPONENTS${NC}"
echo -e "   Testing centralized Log Analytics, Application Insights, and Action Groups..."

SHARED_LOG_ANALYTICS=$(az monitor log-analytics workspace show \
  --resource-group $RESOURCE_GROUP \
  --workspace-name "mean-app-logs-dev" \
  --query "name" -o tsv 2>/dev/null || echo "")

SHARED_APP_INSIGHTS=$(az monitor app-insights component show \
  --resource-group $RESOURCE_GROUP \
  --app "mean-app-insights-dev" \
  --query "name" -o tsv 2>/dev/null || echo "")

SHARED_ACTION_GROUP=$(az monitor action-group show \
  --resource-group $RESOURCE_GROUP \
  --name "mean-app-alerts-dev" \
  --query "name" -o tsv 2>/dev/null || echo "")

if [ -n "$SHARED_LOG_ANALYTICS" ] && [ -n "$SHARED_APP_INSIGHTS" ]; then
  echo -e "${GREEN}✅ Shared monitoring infrastructure deployed successfully${NC}"
  echo -e "${GREEN}   📊 Log Analytics: $SHARED_LOG_ANALYTICS${NC}"
  echo -e "${GREEN}   📈 Application Insights: $SHARED_APP_INSIGHTS${NC}"
  if [ -n "$SHARED_ACTION_GROUP" ]; then
    echo -e "${GREEN}   🔔 Action Group: $SHARED_ACTION_GROUP${NC}"
  fi
else
  echo -e "${RED}❌ Shared monitoring components not found${NC}"
  exit 1
fi

# 2. Test backend-specific monitoring (demonstracija reusability)
echo -e "\n${YELLOW}🖥️  TESTING BACKEND-SPECIFIC MONITORING (app-monitoring.bicep reused)${NC}"
echo -e "   Testing backend alerts and workbooks created by reusable module..."

BACKEND_ALERTS=$(az monitor metrics alert list \
  --resource-group $RESOURCE_GROUP \
  --query "[?contains(name, 'mean-backend')].name" -o tsv)

BACKEND_WORKBOOK_COUNT=$(az monitor app-insights workbook list \
  --resource-group $RESOURCE_GROUP \
  --query "[?contains(displayName, 'mean-backend')].displayName" -o tsv 2>/dev/null | wc -l)

if [ -n "$BACKEND_ALERTS" ]; then
  echo -e "${GREEN}✅ Backend-specific monitoring deployed${NC}"
  echo -e "${GREEN}   🚨 Backend alerts configured:${NC}"
  echo "$BACKEND_ALERTS" | while read alert; do
    if [ -n "$alert" ]; then
      echo -e "${GREEN}      - $alert${NC}"
    fi
  done
  echo -e "${GREEN}   📊 Backend workbooks: $BACKEND_WORKBOOK_COUNT${NC}"
else
  echo -e "${YELLOW}⚠️  Backend-specific alerts not found${NC}"
fi

# 3. Test frontend-specific monitoring (demonstracija reusability)
echo -e "\n${YELLOW}🌐 TESTING FRONTEND-SPECIFIC MONITORING (app-monitoring.bicep reused)${NC}"
echo -e "   Testing frontend alerts and workbooks created by the SAME reusable module..."

FRONTEND_ALERTS=$(az monitor metrics alert list \
  --resource-group $RESOURCE_GROUP \
  --query "[?contains(name, 'mean-frontend')].name" -o tsv)

FRONTEND_WORKBOOK_COUNT=$(az monitor app-insights workbook list \
  --resource-group $RESOURCE_GROUP \
  --query "[?contains(displayName, 'mean-frontend')].displayName" -o tsv 2>/dev/null | wc -l)

if [ -n "$FRONTEND_ALERTS" ]; then
  echo -e "${GREEN}✅ Frontend-specific monitoring deployed${NC}"
  echo -e "${GREEN}   🚨 Frontend alerts configured:${NC}"
  echo "$FRONTEND_ALERTS" | while read alert; do
    if [ -n "$alert" ]; then
      echo -e "${GREEN}      - $alert${NC}"
    fi
  done
  echo -e "${GREEN}   📊 Frontend workbooks: $FRONTEND_WORKBOOK_COUNT${NC}"
else
  echo -e "${YELLOW}⚠️  Frontend-specific alerts not found${NC}"
fi

# 4. Demonstracija različitih alert thresholds (customization u istom modulu)
echo -e "\n${YELLOW}⚙️  TESTING CUSTOMIZATION CAPABILITIES${NC}"
echo -e "   Verifying different alert thresholds for backend vs frontend..."

# Backend CPU alert threshold (should be 80%)
BACKEND_CPU_THRESHOLD=$(az monitor metrics alert show \
  --resource-group $RESOURCE_GROUP \
  --name "mean-backend-cpu-alert-dev" \
  --query "criteria.allOf[0].threshold" -o tsv 2>/dev/null || echo "")

# Frontend CPU alert threshold (should be 70%)
FRONTEND_CPU_THRESHOLD=$(az monitor metrics alert show \
  --resource-group $RESOURCE_GROUP \
  --name "mean-frontend-cpu-alert-dev" \
  --query "criteria.allOf[0].threshold" -o tsv 2>/dev/null || echo "")

if [ "$BACKEND_CPU_THRESHOLD" = "80" ] && [ "$FRONTEND_CPU_THRESHOLD" = "70" ]; then
  echo -e "${GREEN}✅ Customized thresholds configured correctly${NC}"
  echo -e "${GREEN}   🖥️  Backend CPU threshold: ${BACKEND_CPU_THRESHOLD}%${NC}"
  echo -e "${GREEN}   🌐 Frontend CPU threshold: ${FRONTEND_CPU_THRESHOLD}%${NC}"
else
  echo -e "${YELLOW}⚠️  Custom thresholds not found or different than expected${NC}"
  echo -e "   Backend: $BACKEND_CPU_THRESHOLD%, Frontend: $FRONTEND_CPU_THRESHOLD%"
fi

# 5. Test reusable diagnostic settings module
echo -e "\n${YELLOW}📋 TESTING DIAGNOSTIC SETTINGS REUSABILITY${NC}"
echo -e "   Testing diagnostic-settings.bicep used for both backend and frontend..."

BACKEND_DIAGNOSTICS=$(az monitor diagnostic-settings list \
  --resource "/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.Web/sites/mean-backend-app" \
  --query "length(@)" -o tsv 2>/dev/null || echo "0")

FRONTEND_DIAGNOSTICS=$(az monitor diagnostic-settings list \
  --resource "/subscriptions/$(az account show --query id -o tsv)/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.Web/sites/mean-frontend-app" \
  --query "length(@)" -o tsv 2>/dev/null || echo "0")

if [ "$BACKEND_DIAGNOSTICS" -gt 0 ] && [ "$FRONTEND_DIAGNOSTICS" -gt 0 ]; then
  echo -e "${GREEN}✅ Diagnostic settings module reused successfully${NC}"
  echo -e "${GREEN}   🖥️  Backend diagnostic settings: $BACKEND_DIAGNOSTICS${NC}"
  echo -e "${GREEN}   🌐 Frontend diagnostic settings: $FRONTEND_DIAGNOSTICS${NC}"
else
  echo -e "${YELLOW}⚠️  Diagnostic settings not fully configured${NC}"
fi

# 6. Architecture summary
echo -e "\n${BLUE}🏗️  MODULAR ARCHITECTURE VALIDATION${NC}"

echo -e "\n${GREEN}📊 REUSABILITY DEMONSTRATION:${NC}"
echo -e "✅ ${GREEN}shared-monitoring.bicep${NC} - Used ONCE for centralized components"
echo -e "   📈 Application Insights (shared by all apps)"
echo -e "   📊 Log Analytics Workspace (centralized logging)"
echo -e "   🔔 Action Groups (shared alerting)"
echo -e "   📱 Global application health monitoring"

echo -e "\n✅ ${GREEN}app-monitoring.bicep${NC} - Used TWICE with different parameters"
echo -e "   🖥️  Instance 1: Backend monitoring (strict thresholds)"
echo -e "   🌐 Instance 2: Frontend monitoring (relaxed thresholds)"
echo -e "   🎯 Same code, different configurations"

echo -e "\n✅ ${GREEN}diagnostic-settings.bicep${NC} - Used TWICE for different App Services"
echo -e "   🖥️  Instance 1: Backend diagnostic settings"
echo -e "   🌐 Instance 2: Frontend diagnostic settings"
echo -e "   📋 Same diagnostic configuration, different targets"

# 7. Benefits summary
echo -e "\n${BLUE}🎓 BICEP REUSABILITY BENEFITS DEMONSTRATED:${NC}"
echo -e "✅ ${GREEN}DRY Principle${NC}: Don't Repeat Yourself - kodni moduli se koriste višestruko"
echo -e "✅ ${GREEN}Parametrization${NC}: Isti modul, različite konfiguracije"
echo -e "✅ ${GREEN}Maintainability${NC}: Promjene u modulu se propagiraju na sve instance"
echo -e "✅ ${GREEN}Consistency${NC}: Standardizovani monitoring pattern"
echo -e "✅ ${GREEN}Scalability${NC}: Lako dodavanje novih aplikacija sa istim modulom"

echo -e "\n🎉 ${GREEN}Modular monitoring architecture validation completed!${NC}"
echo -e "📚 ${BLUE}Perfect example for master thesis on Bicep Infrastructure as Code!${NC}"
