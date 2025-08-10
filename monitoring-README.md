# 📊 Modular Monitoring Infrastructure za MEAN Stack

Ovaj folder sadrži **modularnu monitoring infrastrukturu** implementiranu kroz Azure Bicep koja demonstrira **reusability** i **best practices** za Infrastructure as Code.

## 🏗️ Modularna Arhitektura

```
┌─────────────────────────────────────────────────────────────────┐
│                    MODULAR MONITORING DESIGN                   │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌─────────────────────────────────────────────────────────────┐ │
│  │           SHARED MONITORING (shared-monitoring.bicep)      │ │
│  │  ┌─────────────┐ ┌─────────────┐ ┌─────────────────────┐   │ │
│  │  │Log Analytics│ │Application  │ │   Action Groups     │   │ │
│  │  │ Workspace   │ │  Insights   │ │  (Email/SMS/Web)    │   │ │
│  │  └─────────────┘ └─────────────┘ └─────────────────────┘   │ │
│  └─────────────────────────────────────────────────────────────┘ │
│                                │                                 │
│               ┌─────────────────┼─────────────────┐               │
│               │                 │                 │               │
│  ┌────────────▼──────────────┐  │  ┌──────────────▼─────────────┐ │
│  │ APP MONITORING (reused)   │  │  │ APP MONITORING (reused)    │ │
│  │ (app-monitoring.bicep)    │  │  │ (app-monitoring.bicep)     │ │
│  │                           │  │  │                            │ │
│  │ BACKEND INSTANCE:         │  │  │ FRONTEND INSTANCE:         │ │
│  │ • CPU Alert (80%)         │  │  │ • CPU Alert (70%)          │ │
│  │ • Memory Alert (85%)      │  │  │ • Memory Alert (80%)       │ │
│  │ • Response Time (3s)      │  │  │ • Response Time (5s)       │ │
│  │ • Backend-specific KQL    │  │  │ • Frontend-specific KQL    │ │
│  │ • Backend Workbook        │  │  │ • Frontend Workbook        │ │
│  └───────────────────────────┘  │  └────────────────────────────┘ │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

## 📁 Modularni Fajlovi

| Fajl | Tip | Reusability | Opis |
|------|-----|-------------|------|
| `shared-monitoring.bicep` | **Shared** | ✅ Jednom po projektu | Log Analytics, App Insights, Action Groups |
| `app-monitoring.bicep` | **Reusable** | ✅ Jednom po aplikaciji | App-specific alerts, workbooks, queries |
| `diagnostic-settings.bicep` | **Reusable** | ✅ Jednom po resursu | Diagnostic settings za bilo koji App Service |
| `test-modular-monitoring.sh` | **Test** | - | Validacija modularnog pristupa |

## 🔧 Reusable Components

### 1. **Shared Components** (1x po projektu)
```bicep
// shared-monitoring.bicep se poziva JEDNOM
module sharedMonitoring './shared-monitoring.bicep' = {
  name: 'shared-monitoring'
  params: {
    applicationName: 'mean-app'
    environment: 'dev'
    alertEmailAddresses: ['admin@example.com']
  }
}
```

### 2. **App-Specific Components** (Nx po aplikaciji)
```bicep
// app-monitoring.bicep se poziva za SVAKU aplikaciju sa različitim parametrima

// BACKEND instance
module backendMonitoring './app-monitoring.bicep' = {
  name: 'backend-monitoring'
  params: {
    appName: 'mean-backend'
    appType: 'backend'
    appServiceName: 'mean-backend-app'
    alertThresholds: {
      cpuPercentage: 80        // Stroži threshold
      responseTimeSeconds: 3   // Brži response
    }
  }
}

// FRONTEND instance (ISTI modul, različiti parametri!)
module frontendMonitoring './app-monitoring.bicep' = {
  name: 'frontend-monitoring'
  params: {
    appName: 'mean-frontend'
    appType: 'frontend'
    appServiceName: 'mean-frontend-app'
    alertThresholds: {
      cpuPercentage: 70        // Blaži threshold
      responseTimeSeconds: 5   // Sporiji response OK
    }
  }
}
```

### 3. **Resource-Specific Components** (1x po resursu)
```bicep
// diagnostic-settings.bicep se poziva za SVAKI App Service
module backendDiagnostics './diagnostic-settings.bicep' = {
  name: 'backend-diagnostics'
  params: {
    appServiceName: 'mean-backend-app'
    logAnalyticsWorkspaceId: sharedMonitoring.outputs.logAnalyticsWorkspaceId
  }
}

module frontendDiagnostics './diagnostic-settings.bicep' = {
  name: 'frontend-diagnostics'
  params: {
    appServiceName: 'mean-frontend-app'
    logAnalyticsWorkspaceId: sharedMonitoring.outputs.logAnalyticsWorkspaceId
  }
}
```

## 🎯 Prednosti Modularnog Pristupa

### ✅ **DRY Principle (Don't Repeat Yourself)**
- `app-monitoring.bicep` se koristi za backend I frontend
- `diagnostic-settings.bicep` se koristi za sve App Services
- Nema dupliciranja koda

### ✅ **Parametrization & Customization**
```bicep
// Isti modul, različite konfiguracije
alertThresholds: {
  cpuPercentage: 80     // Backend: stroži
  cpuPercentage: 70     // Frontend: blaži
}
```

### ✅ **Maintainability**
- Promjene u modulu se propagiraju na sve instance
- Centralizovano održavanje logike
- Jednostavno dodavanje novih aplikacija

### ✅ **Consistency**
- Standardizovani monitoring pattern
- Jedinstveni naming conventions
- Identična konfiguracija alert-a

### ✅ **Scalability**
```bicep
// Dodavanje treće aplikacije je jednostavno:
module apiMonitoring './app-monitoring.bicep' = {
  name: 'api-monitoring'
  params: {
    appName: 'mean-api'
    appType: 'api'
    // ... custom parameters
  }
}
```

## 🧪 Testing Modular Design

Koristite test skriptu za validaciju reusability-ja:

```bash
./test-modular-monitoring.sh
```

Ova skripta validira:
- ✅ Shared components (kreiran jednom)
- ✅ Backend monitoring (kreiran through reusable module)
- ✅ Frontend monitoring (kreiran through ISTI reusable module)
- ✅ Different thresholds (customization)
- ✅ Diagnostic settings reusability

## 🔧 Komponente

### 1. **Log Analytics Workspace** 
- 📊 Centralno mesto za sve logove i metrike
- 🗓️ Configurable retention period (default: 30 dana)
- 💰 Daily quota limit (5GB) za cost control

### 2. **Application Insights**
- 📈 Performance monitoring za frontend i backend
- 🐛 Automatic error tracking
- 👥 User behavior analytics
- 🔄 Real-time telemetry

### 3. **Metric Alerts**
- 🚨 **CPU Alert**: > 80% za 15 minuta
- 🧠 **Memory Alert**: > 85% za 15 minuta  
- ⏱️ **Response Time Alert**: > 5 sekundi
- ❌ **HTTP 5xx Errors Alert**: > 5 grešaka u 5 minuta

### 4. **Query-based Alerts**
- 📝 Custom KQL queries za business-specific alerting
- 🔍 Pattern detection u logovima
- 📊 Complex aggregation alerts

### 5. **Action Groups**
- 📧 Email notifikacije
- 🔔 SMS alerts (može se proširiti)
- 🤖 Webhook integracije

### 6. **Workbooks (Dashboards)**
- 📊 Custom monitoring dashboards
- 📈 Performance vizuelizacije
- 👥 User analytics

### 7. **Diagnostic Settings**
- 📋 HTTP logovi App Services
- 🖥️ Console logovi
- 📱 Application logovi
- ⚡ Platform metrike

## 🚀 Deployment

### 1. Osnovni deployment (bez email alerts)

```bash
az deployment group create \
  --resource-group master-thesis-rg \
  --template-file main.bicep \
  --parameters dbPassword="SecurePassword123!"
```

### 2. Deployment sa email alerts

```bash
az deployment group create \
  --resource-group master-thesis-rg \
  --template-file main.bicep \
  --parameters @main.parameters.json
```

### 3. Samo monitoring komponente

```bash
az deployment group create \
  --resource-group master-thesis-rg \
  --template-file monitoring.bicep \
  --parameters \
    applicationName="mean-app" \
    environment="dev" \
    alertEmailAddresses='["admin@example.com"]' \
    backendAppServiceName="mean-backend-app" \
    frontendAppServiceName="mean-frontend-app"
```

## 🧪 Testing

Pokrenite test skriptu da verifikujete monitoring setup:

```bash
# Set environment variables
export RESOURCE_GROUP="master-thesis-rg"
export APP_INSIGHTS_NAME="mean-app-insights-dev"
export LOG_ANALYTICS_NAME="mean-app-logs-dev"

# Run tests
./test-monitoring.sh
```

## 📊 Korisni KQL Queries

### Performance Analysis

```kusto
// Average response time po endpointima
requests
| where timestamp > ago(24h)
| summarize avg(duration), count() by name
| order by avg_duration desc
```

### Error Analysis

```kusto
// Top greške u aplikaciji
exceptions
| where timestamp > ago(24h)
| summarize count() by type, outerMessage
| order by count_ desc
| take 10
```

### User Activity

```kusto
// Aktivni korisnici po satima
pageViews
| where timestamp > ago(24h)
| summarize users = dcount(user_Id) by bin(timestamp, 1h)
| render timechart
```

### Database Performance

```kusto
// Mongo DB dependency performance
dependencies
| where type contains "MongoDB" or target contains "cosmos"
| where timestamp > ago(1h)
| summarize avg(duration), count(), percentile(duration, 95) by name
| order by avg_duration desc
```

## 🔗 Integracija sa Aplikacijom

### Backend (Node.js)
1. Instaliraj `applicationinsights` npm paket
2. Dodaj na vrh `server.js`: `require('applicationinsights').setup().start()`
3. Koristi environment variable: `APPLICATIONINSIGHTS_CONNECTION_STRING`

### Frontend (Angular)
1. Instaliraj `@microsoft/applicationinsights-web`
2. Konfigurišu u `app.module.ts`
3. Dodaj custom telemetry service

**Detaljno uputstvo:** [application-insights-integration.md](./application-insights-integration.md)

## 📈 Monitoring Best Practices

### 1. **Golden Signals**
- ✅ **Latency**: Response time alerts
- ✅ **Traffic**: Request volume monitoring  
- ✅ **Errors**: 4xx/5xx tracking
- ✅ **Saturation**: CPU/Memory usage

### 2. **Alert Fatigue Prevention**
- 🎯 Smart thresholds based na historical data
- ⏱️ Proper evaluation windows (5-15 minuta)
- 📱 Severity-based routing
- 🔕 Maintenance mode capabilities

### 3. **Cost Optimization**
- 📊 Daily quota limits na Log Analytics
- 🗓️ Appropriate retention periods
- 🎯 Selective log collection
- 📈 Regular usage reviews

## 🔍 Troubleshooting

### Common Issues

1. **Application Insights not receiving data**
   - Provjeri connection string
   - Verifikuj da je SDK inicijalizovan
   - Provjeri network connectivity

2. **Alerts ne fire**
   - Provjeri metric thresholds
   - Verifikuj evaluation windows
   - Provjeri Action Group konfiguraciju

3. **High monitoring costs**
   - Implement log sampling
   - Review retention policies
   - Optimize query complexity

### Debugging Commands

```bash
# Check Application Insights config
az monitor app-insights component show --app mean-app-insights-dev -g master-thesis-rg

# List active alerts
az monitor metrics alert list -g master-thesis-rg --query "[?enabled].name"

# Check diagnostic settings
az monitor diagnostic-settings list --resource-uri "/subscriptions/{sub}/resourceGroups/master-thesis-rg/providers/Microsoft.Web/sites/mean-backend-app"
```

## 🎓 Master Thesis Relevance

Ovaj monitoring setup demonstrira:

✅ **Infrastructure as Code**: Kompletna monitoring infrastruktura kroz Bicep  
✅ **Observability**: Three pillars (metrics, logs, traces)  
✅ **Automation**: Automated alerting i response  
✅ **Cost Management**: Budget controls i optimization  
✅ **Best Practices**: Enterprise-ready monitoring patterns  
✅ **Integration**: Seamless app-to-infrastructure connection  

Odličan primer za demonstraciju Azure Bicep mogućnosti u enterprise scenarios! 🚀
