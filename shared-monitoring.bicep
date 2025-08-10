// shared-monitoring.bicep
// Bicep module za zajedničke monitoring komponente koji se koriste između svih aplikacija
// Implementira Log Analytics Workspace, Action Groups, i zajedničke alerting resurse

@description('Lokacija za monitoring resurse')
param location string = resourceGroup().location

@description('Naziv aplikacije (prefix za sve monitoring resurse)')
param applicationName string = 'mean-app'

@description('Environment tag (dev, test, prod)')
param environment string = 'dev'

@description('Retention period za logove u danima')
param logRetentionDays int = 30

@description('Email adrese za alert notifikacije')
param alertEmailAddresses array = []

// 1. Log Analytics Workspace - osnova za sve logove (zajednički za sve aplikacije)
resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: '${applicationName}-logs-${environment}'
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
    workspaceCapping: {
      dailyQuotaGb: 5 // Ograniči na 5GB dnevno (cost control)
    }
  }
  tags: {
    Environment: environment
    Application: applicationName
    Purpose: 'Shared Monitoring'
  }
}

// 2. Application Insights - centralni za sav telemetry
resource applicationInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: '${applicationName}-insights-${environment}'
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    Flow_Type: 'Bluefield'
    Request_Source: 'rest'
    WorkspaceResourceId: logAnalyticsWorkspace.id
    IngestionMode: 'LogAnalytics'
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
  }
  tags: {
    Environment: environment
    Application: applicationName
    Purpose: 'Shared Application Telemetry'
  }
}

// 3. Action Group za alert notifikacije (zajednički za sve aplikacije)
resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = if (length(alertEmailAddresses) > 0) {
  name: '${applicationName}-alerts-${environment}'
  location: 'Global'
  properties: {
    groupShortName: 'MeanAlerts'
    enabled: true
    emailReceivers: [
      for email in alertEmailAddresses: {
        name: replace(email, '@', '-at-')
        emailAddress: email
        useCommonAlertSchema: true
      }
    ]
    smsReceivers: []
    webhookReceivers: []
  }
  tags: {
    Environment: environment
    Application: applicationName
    Purpose: 'Shared Alert Notifications'
  }
}

// 4. Global Application Health Alert (application-wide, ne app-specific)
resource globalApplicationHealthAlert 'Microsoft.Insights/scheduledQueryRules@2023-03-15-preview' = {
  name: '${applicationName}-global-health-alert-${environment}'
  location: location
  properties: {
    displayName: 'Global Application Health Alert'
    description: 'Alert for critical application-wide issues'
    severity: 1
    enabled: true
    evaluationFrequency: 'PT5M'
    windowSize: 'PT15M'
    scopes: [
      applicationInsights.id
    ]
    criteria: {
      allOf: [
        {
          query: '''
            union traces, exceptions, requests
            | where timestamp > ago(15m)
            | where severityLevel >= 3 or (success == false and resultCode startswith "5")
            | summarize criticalEvents = count() by bin(timestamp, 5m)
            | where criticalEvents > 20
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
      actionGroups: length(alertEmailAddresses) > 0 ? [actionGroup.id] : []
      customProperties: {}
    }
  }
}

// 5. Application-wide Workbook za kompletan overview
resource applicationWorkbook 'Microsoft.Insights/workbooks@2023-06-01' = {
  name: guid('${applicationName}-global-workbook-${environment}')
  location: location
  kind: 'shared'
  properties: {
    displayName: '${applicationName} Global Monitoring Dashboard'
    serializedData: '''
    {
      "version": "Notebook/1.0",
      "items": [
        {
          "type": 1,
          "content": {
            "json": "# MEAN Stack Global Application Monitoring\\n\\nOverview of complete application health, performance, and user activity across all services."
          },
          "name": "global-title"
        },
        {
          "type": 10,
          "content": {
            "chartId": "global-overview",
            "version": "MetricsItem/2.0",
            "size": 0,
            "chartType": 2,
            "metricScope": 0,
            "timeContext": {
              "durationMs": 3600000
            }
          },
          "name": "global-overview-chart"
        }
      ]
    }
    '''
    category: 'workbook'
    sourceId: applicationInsights.id
  }
  tags: {
    Environment: environment
    Application: applicationName
    Purpose: 'Global Monitoring Dashboard'
  }
}

// Outputs za integration sa app-specific monitoring modulima
output logAnalyticsWorkspaceId string = logAnalyticsWorkspace.id
output logAnalyticsWorkspaceName string = logAnalyticsWorkspace.name
output applicationInsightsId string = applicationInsights.id
output applicationInsightsInstrumentationKey string = applicationInsights.properties.InstrumentationKey
output applicationInsightsConnectionString string = applicationInsights.properties.ConnectionString
output actionGroupId string = length(alertEmailAddresses) > 0 ? actionGroup.id : ''
output globalWorkbookId string = applicationWorkbook.id
