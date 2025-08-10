# Application Insights Integration Guide

Ovaj guide objašnjava kako da integrirate Azure Application Insights u vašu MEAN stack aplikaciju za kompletno monitoring.

## 1. Backend (Node.js/Express) Integration

### 1.1 Instalacija Application Insights SDK

```bash
cd mean-docker/backend
npm install applicationinsights
```

### 1.2 Ažuriranje backend koda

Dodajte na vrh `server.js` ili `app.js` fajla (MORA biti prva linija):

```javascript
// BITNO: Application Insights mora biti prva linija!
const appInsights = require('applicationinsights');

// Konfiguracija Application Insights
appInsights.setup(process.env.APPLICATIONINSIGHTS_CONNECTION_STRING)
  .setAutoCollectRequests(true)        // Automatsko praćenje HTTP zahtjeva
  .setAutoCollectPerformance(true)     // Performance counters
  .setAutoCollectExceptions(true)      // Neuhvaćene greške
  .setAutoCollectDependencies(true)    // External dependencies (Mongo, HTTP pozivi)
  .setAutoCollectConsole(true)         // Console.log poruke
  .setUseDiskRetryCaching(true)        // Retry logika
  .setSendLiveMetrics(true)            // Live Metrics stream
  .setDistributedTracingMode(appInsights.DistributedTracingModes.AI_AND_W3C);

// Pokreni Application Insights
appInsights.start();

// Dobij client za custom telemetry
const client = appInsights.defaultClient;

// Ostatak vašeg koda...
const express = require('express');
const app = express();
```

### 1.3 Custom telemetry (opcionalno)

```javascript
// Custom events
client.trackEvent({
  name: 'UserLogin',
  properties: {
    userId: 'user123',
    method: 'email'
  }
});

// Custom metrics
client.trackMetric({
  name: 'ContactsCreated',
  value: 1
});

// Custom dependencies (za MongoDB pozive)
client.trackDependency({
  target: 'MongoDB',
  name: 'insertContact',
  data: 'contacts.insertOne',
  duration: 150,
  resultCode: 0,
  success: true
});

// Custom traces/logging
client.trackTrace({
  message: 'Processing contact creation',
  severity: appInsights.Contracts.SeverityLevel.Information,
  properties: {
    operation: 'createContact',
    requestId: req.id
  }
});
```

### 1.4 Error handling middleware

```javascript
// Dodajte na kraj vaših middleware-a
app.use((err, req, res, next) => {
  // Log greške u Application Insights
  client.trackException({
    exception: err,
    properties: {
      url: req.url,
      method: req.method,
      userId: req.user?.id
    }
  });
  
  // Standardno error handling
  res.status(500).json({ error: 'Internal Server Error' });
});
```

## 2. Frontend (Angular) Integration

### 2.1 Instalacija Application Insights SDK

```bash
cd mean-docker/frontend
npm install @microsoft/applicationinsights-web
npm install @microsoft/applicationinsights-angularplugin-js
```

### 2.2 Ažuriranje app.module.ts

```typescript
import { NgModule, ErrorHandler } from '@angular/core';
import { ApplicationInsights } from '@microsoft/applicationinsights-web';
import { AngularPlugin, AngularPluginService } from '@microsoft/applicationinsights-angularplugin-js';

// Application Insights konfiguracija
const angularPlugin = new AngularPlugin();
const appInsights = new ApplicationInsights({
  config: {
    connectionString: 'YOUR_CONNECTION_STRING_HERE', // Iz environment variables
    extensions: [angularPlugin],
    extensionConfig: {
      [angularPlugin.identifier]: { router: undefined } // Dodajemo router kasnije
    },
    enableAutoRouteTracking: true, // Automatsko praćenje ruta
    enableCorsCorrelation: true,   // CORS korelacija sa backend-om
    enableRequestHeaderTracking: true,
    enableResponseHeaderTracking: true
  }
});

appInsights.loadAppInsights();

@NgModule({
  // ... vaši imports, declarations...
  providers: [
    {
      provide: AngularPluginService,
      useFactory: () => angularPlugin,
    },
    // Custom error handler
    {
      provide: ErrorHandler,
      useClass: ApplicationInsightsErrorHandler
    }
  ],
  // ...
})
export class AppModule {
  constructor(private angularPluginService: AngularPluginService, private router: Router) {
    // Dodeli router AngularPlugin-u
    this.angularPluginService.init(this.router);
  }
}
```

### 2.3 Custom Error Handler

```typescript
// application-insights-error-handler.ts
import { ErrorHandler, Injectable } from '@angular/core';
import { ApplicationInsights } from '@microsoft/applicationinsights-web';

@Injectable()
export class ApplicationInsightsErrorHandler implements ErrorHandler {
  handleError(error: any): void {
    // Log greške u Application Insights
    ApplicationInsights.trackException({
      exception: error,
      properties: {
        component: 'Angular Frontend',
        url: window.location.href
      }
    });
    
    // Standardno error handling
    console.error('An error occurred:', error);
  }
}
```

### 2.4 Service za custom telemetry

```typescript
// telemetry.service.ts
import { Injectable } from '@angular/core';
import { ApplicationInsights } from '@microsoft/applicationinsights-web';

@Injectable({
  providedIn: 'root'
})
export class TelemetryService {
  
  trackEvent(name: string, properties?: any, measurements?: any) {
    ApplicationInsights.trackEvent({ name, properties, measurements });
  }
  
  trackPageView(name?: string, uri?: string) {
    ApplicationInsights.trackPageView({ name, uri });
  }
  
  trackMetric(name: string, average: number, properties?: any) {
    ApplicationInsights.trackMetric({ name, average }, properties);
  }
  
  trackTrace(message: string, properties?: any) {
    ApplicationInsights.trackTrace({ message }, properties);
  }
}
```

## 3. Environment Variables Setup

### 3.1 Backend .env

```bash
# Application Insights
APPLICATIONINSIGHTS_CONNECTION_STRING=InstrumentationKey=xxx;IngestionEndpoint=https://...
```

### 3.2 Frontend environment.ts

```typescript
export const environment = {
  production: false,
  apiUrl: 'http://localhost:3000',
  applicationInsights: {
    connectionString: 'InstrumentationKey=xxx;IngestionEndpoint=https://...'
  }
};
```

## 4. Docker Integration

### 4.1 Backend Dockerfile - dodajte environment variable

```dockerfile
# U vašem backend Dockerfile-u
ENV APPLICATIONINSIGHTS_CONNECTION_STRING=""
```

### 4.2 Frontend Dockerfile - build-time varijable

```dockerfile
# U vašem frontend Dockerfile-u
ARG APPLICATIONINSIGHTS_CONNECTION_STRING
ENV APPLICATIONINSIGHTS_CONNECTION_STRING=$APPLICATIONINSIGHTS_CONNECTION_STRING
```

## 5. Key Vault Integration

Dodajte Application Insights connection string u Key Vault kao secret:

```bash
# Azure CLI komanda
az keyvault secret set \
  --vault-name "mean-keyvault" \
  --name "application-insights-connection-string" \
  --value "InstrumentationKey=xxx;IngestionEndpoint=https://..."
```

## 6. Korisni Queries za Log Analytics

### 6.1 Najčešće greške

```kusto
exceptions
| where timestamp > ago(24h)
| summarize count() by type, outerMessage
| order by count_ desc
```

### 6.2 Performance metrike

```kusto
requests
| where timestamp > ago(1h)
| summarize avg(duration), count() by bin(timestamp, 5m)
| render timechart
```

### 6.3 User aktivnost

```kusto
pageViews
| where timestamp > ago(24h)
| summarize users = dcount(user_Id), sessions = dcount(session_Id)
```

### 6.4 Database dependency performance

```kusto
dependencies
| where type == "MongoDB" or target contains "cosmos"
| where timestamp > ago(1h)
| summarize avg(duration), count(), percentile(duration, 95) by name
| order by avg_duration desc
```

## 7. Alerts Setup

Vaš monitoring.bicep već ima osnovne alerts, ali možete dodati i custom alert na osnovu telemetrije:

```bicep
// Custom Application Insights alert
resource customTelemetryAlert 'Microsoft.Insights/scheduledQueryRules@2023-03-15-preview' = {
  name: 'high-error-rate-alert'
  location: location
  properties: {
    displayName: 'High Error Rate'
    description: 'Alert when error rate exceeds 5% in 10 minutes'
    severity: 2
    enabled: true
    evaluationFrequency: 'PT5M'
    windowSize: 'PT10M'
    scopes: [applicationInsights.id]
    criteria: {
      allOf: [
        {
          query: '''
            requests
            | where timestamp > ago(10m)
            | summarize total = count(), errors = countif(success == false)
            | extend errorRate = errors * 100.0 / total
            | where errorRate > 5
          '''
          timeAggregation: 'Count'
          operator: 'GreaterThan'
          threshold: 0
        }
      ]
    }
  }
}
```

Ova integracija će vam omogućiti:
- ✅ Automatsko praćenje HTTP zahtjeva
- ✅ Performance monitoring
- ✅ Error tracking i exception handling
- ✅ User behavior analytics
- ✅ Custom telemetry za business metrics
- ✅ Real-time monitoring dashboards
- ✅ Intelligent alerts

Ovo je odličan deo za demonstraciju monitoring mogućnosti u vašem master radu!
