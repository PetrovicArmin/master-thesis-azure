// app-monitoring.bicep
// Bicep module za app-specific monitoring komponente (backend ili frontend)
// Implementira Metric Alerts, Query Alerts, i custom Workbooks za specifičnu aplikaciju
// REUSABLE: Može se pozvati jednom za backend i jednom za frontend

@description('Lokacija za monitoring resurse')
param location string = resourceGroup().location

@description('Naziv aplikacije (backend ili frontend)')
param appName string

@description('Tip aplikacije (backend, frontend)')
param appType string

@description('Environment tag (dev, test, prod)')
param environment string = 'dev'

@description('App Service name za koji se kreiraju alerts')
param appServiceName string

@description('Application Insights ID (iz shared-monitoring modula)')
param applicationInsightsId string

@description('Action Group ID za alerts (iz shared-monitoring modula)')
param actionGroupId string = ''

@description('Custom alert thresholds za specifičnu aplikaciju')
param alertThresholds object = {
  cpuPercentage: 80
  memoryPercentage: 85
  responseTimeSeconds: 5
  http5xxCount: 5
}

// 1. CPU Alert specifičan za ovu aplikaciju
resource appCpuAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${appName}-cpu-alert-${environment}'
  location: 'Global'
  properties: {
    description: 'Alert when ${appType} CPU usage is over ${alertThresholds.cpuPercentage}%'
    severity: 2
    enabled: true
    scopes: [
      resourceId('Microsoft.Web/sites', appServiceName)
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'HighCpuUsage'
          metricName: 'CpuPercentage'
          operator: 'GreaterThan'
          threshold: alertThresholds.cpuPercentage
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: !empty(actionGroupId) ? [
      {
        actionGroupId: actionGroupId
        webHookProperties: {}
      }
    ] : []
  }
  tags: {
    Environment: environment
    Application: appName
    AppType: appType
    Purpose: 'Performance Monitoring'
  }
}

// 2. Memory Alert specifičan za ovu aplikaciju
resource appMemoryAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${appName}-memory-alert-${environment}'
  location: 'Global'
  properties: {
    description: 'Alert when ${appType} memory usage is over ${alertThresholds.memoryPercentage}%'
    severity: 2
    enabled: true
    scopes: [
      resourceId('Microsoft.Web/sites', appServiceName)
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'HighMemoryUsage'
          metricName: 'MemoryPercentage'
          operator: 'GreaterThan'
          threshold: alertThresholds.memoryPercentage
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: !empty(actionGroupId) ? [
      {
        actionGroupId: actionGroupId
        webHookProperties: {}
      }
    ] : []
  }
}

// 3. Response Time Alert (prilagođen za app type)
resource appResponseTimeAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${appName}-response-time-alert-${environment}'
  location: 'Global'
  properties: {
    description: 'Alert when ${appType} response time is over ${alertThresholds.responseTimeSeconds} seconds'
    severity: 3
    enabled: true
    scopes: [
      resourceId('Microsoft.Web/sites', appServiceName)
    ]
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'SlowResponseTime'
          metricName: 'AverageResponseTime'
          operator: 'GreaterThan'
          threshold: alertThresholds.responseTimeSeconds
          timeAggregation: 'Average'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: !empty(actionGroupId) ? [
      {
        actionGroupId: actionGroupId
        webHookProperties: {}
      }
    ] : []
  }
}

// 4. HTTP 5xx Errors Alert za ovu aplikaciju
resource appHttp5xxAlert 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: '${appName}-http-5xx-alert-${environment}'
  location: 'Global'
  properties: {
    description: 'Alert when ${appType} HTTP 5xx errors occur'
    severity: 1
    enabled: true
    scopes: [
      resourceId('Microsoft.Web/sites', appServiceName)
    ]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allOf: [
        {
          name: 'Http5xxErrors'
          metricName: 'Http5xx'
          operator: 'GreaterThan'
          threshold: alertThresholds.http5xxCount
          timeAggregation: 'Total'
          criterionType: 'StaticThresholdCriterion'
        }
      ]
    }
    actions: !empty(actionGroupId) ? [
      {
        actionGroupId: actionGroupId
        webHookProperties: {}
      }
    ] : []
  }
}

// 5. App-specific Query Alert (različit sadržaj za backend vs frontend)
resource appSpecificLogAlert 'Microsoft.Insights/scheduledQueryRules@2023-03-15-preview' = {
  name: '${appName}-specific-log-alert-${environment}'
  location: location
  properties: {
    displayName: '${appName} ${appType} Specific Issues'
    description: 'Alert for ${appType}-specific critical issues'
    severity: 2
    enabled: true
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    scopes: [
      applicationInsightsId
    ]
    criteria: {
      allOf: [
        {
          // Različiti queries za backend vs frontend
          query: appType == 'backend' ? '''
            union traces, exceptions
            | where timestamp > ago(15m)
            | where cloud_RoleName contains "backend"
            | where severityLevel >= 3 or message contains "DATABASE_ERROR" or message contains "API_ERROR"
            | summarize count() by bin(timestamp, 5m)
            | where count_ > 5
          ''' : '''
            union traces, exceptions, pageViews
            | where timestamp > ago(15m) 
            | where cloud_RoleName contains "frontend"
            | where severityLevel >= 3 or message contains "UI_ERROR" or message contains "NETWORK_ERROR"
            | summarize count() by bin(timestamp, 5m)
            | where count_ > 10
          '''
          timeAggregation: 'Count'
          operator: 'GreaterThan'
          threshold: 0
          failingPeriods: {
            numberOfEvaluationPeriods: 1
            minFailingPeriodsToAlert: 1
          }
        }
      ]
    }
    actions: {
      actionGroups: !empty(actionGroupId) ? [actionGroupId] : []
      customProperties: {
        appName: appName
        appType: appType
      }
    }
  }
}

// 6. App-specific Workbook za detaljnu analizu
resource appWorkbook 'Microsoft.Insights/workbooks@2023-06-01' = {
  name: guid('${appName}-workbook-${environment}')
  location: location
  kind: 'shared'
  properties: {
    displayName: '${appName} ${appType} Monitoring'
    serializedData: '''
    {
      "version": "Notebook/1.0",
      "items": [
        {
          "type": 1,
          "content": {
            "json": "# ${appName} ${appType} Monitoring\\n\\nDetailed performance and error analysis for ${appType} application."
          },
          "name": "app-title"
        },
        {
          "type": 10,
          "content": {
            "chartId": "app-performance",
            "version": "MetricsItem/2.0",
            "size": 0,
            "chartType": 2,
            "metricScope": 0,
            "resourceIds": [
              "/subscriptions/{subscription}/resourceGroups/{resourceGroup}/providers/Microsoft.Web/sites/${appServiceName}"
            ],
            "timeContext": {
              "durationMs": 3600000
            },
            "metrics": [
              {
                "namespace": "Microsoft.Web/sites",
                "metric": "Microsoft.Web/sites--Requests",
                "aggregation": 1
              },
              {
                "namespace": "Microsoft.Web/sites", 
                "metric": "Microsoft.Web/sites--AverageResponseTime",
                "aggregation": 4
              }
            ]
          },
          "name": "app-metrics"
        }
      ]
    }
    '''
    category: 'workbook'
    sourceId: applicationInsightsId
  }
  tags: {
    Environment: environment
    Application: appName
    AppType: appType
    Purpose: 'App-Specific Monitoring'
  }
}

// Outputs za integration
output appWorkbookId string = appWorkbook.id
output cpuAlertId string = appCpuAlert.id
output memoryAlertId string = appMemoryAlert.id
output responseTimeAlertId string = appResponseTimeAlert.id
output http5xxAlertId string = appHttp5xxAlert.id
output appSpecificLogAlertId string = appSpecificLogAlert.id
