// appgw.bicep
// Bicep modul za Application Gateway (WAF) u publicSubnet-u
// Rutira HTTP/HTTPS saobraćaj prema backend poolu (Express backend App Service Private Endpoint)

@description('Resource group location')
param location string = resourceGroup().location
@description('Application Gateway name')
param appGwName string = 'mean-appgw'
@description('Public subnet id (za Application Gateway)')
param publicSubnetId string
@description('Backend private IP adrese ili FQDN-ovi (npr. privatni endpoint backend App Service-a)')
param backendAddresses array

@description('Frontend public IP name')
param publicIpName string = 'mean-appgw-pip'

@description('SKU za Application Gateway (npr. WAF_v2, Standard_v2)')
param skuName string = 'Standard_v2'

// Public IP za Application Gateway
resource publicIp 'Microsoft.Network/publicIPAddresses@2024-07-01' = {
  name: publicIpName
  location: location
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
    idleTimeoutInMinutes: 4
    dnsSettings: {
      domainNameLabel: uniqueString(appGwName, location)
    }
  }
}

// Application Gateway
resource appGw 'Microsoft.Network/applicationGateways@2024-07-01' = {
  name: appGwName
  location: location
  properties: {
    gatewayIPConfigurations: [
      {
        name: 'appGwIpConfig'
        properties: {
          subnet: {
            id: publicSubnetId
          }
        }
      }
    ]
    frontendIPConfigurations: [
      {
        name: 'appGwFrontendIp'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          publicIPAddress: {
            id: publicIp.id
          }
        }
      }
    ]
    frontendPorts: [
      {
        name: 'httpPort'
        properties: {
          port: 80
        }
      }
      {
        name: 'httpsPort'
        properties: {
          port: 443
        }
      }
    ]
    backendAddressPools: [
      {
        name: 'backendPool'
        properties: {
          backendAddresses: [for addr in backendAddresses: { fqdn: addr }]
        }
      }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'httpSettings'
        properties: {
          port: 3000
          protocol: 'Http'
          pickHostNameFromBackendAddress: true
          probeEnabled: true
          probe: {
            id: resourceId('Microsoft.Network/applicationGateways/probes', appGwName, 'httpProbe')
          }
        }
      }
    ]
    httpListeners: [
      {
        name: 'httpListener'
        properties: {
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', appGwName, 'appGwFrontendIp')
          }
          frontendPort: {
            id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', appGwName, 'httpPort')
          }
          protocol: 'Http'
        }
      }
    ]
    requestRoutingRules: [
      {
        name: 'defaultRule'
        properties: {
          priority: 100
          ruleType: 'Basic'
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', appGwName, 'httpListener')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', appGwName, 'backendPool')
          }
          backendHttpSettings: {
            id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', appGwName, 'httpSettings')
          }
        }
      }
    ]
    sku: {
      name: skuName
      tier: skuName
    }
    autoscaleConfiguration: {
      minCapacity: 1
      maxCapacity: 2
    }
    probes: [
      {
        name: 'httpProbe'
        properties: {
          protocol: 'Http'
          path: '/health' // ili '/' ako nema health endpoint
          interval: 30
          timeout: 30
          unhealthyThreshold: 3
          pickHostNameFromBackendHttpSettings: true
        }
      }
    ]
    enableHttp2: true
    firewallPolicy: null
  }
}

output appGwPublicIp string = publicIp.properties.dnsSettings.fqdn
output appGwId string = appGw.id
