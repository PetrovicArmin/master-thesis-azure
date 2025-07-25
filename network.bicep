// network.bicep
// Ovaj Bicep fajl kreira osnovnu mrežnu infrastrukturu za cloud-native aplikaciju sa bazom, backendom, frontendom i load balancerom.
// Sve je modularno i spremno za povezivanje sa ostalim Bicep modulima (baza, backend, frontend, gateway...)

@description('Lokacija (region) za mrežu, npr. westeurope')
param location string = resourceGroup().location

@description('CIDR adresa za celu VNet mrežu')
param vnetAddressPrefix string = '10.10.0.0/16'

@description('CIDR za subnet u kojem će biti backend i frontend servisi (privatni subnet)')
param appSubnetPrefix string = '10.10.1.0/24'

@description('CIDR za subnet u kojem će biti baza (privatni subnet)')
param dbSubnetPrefix string = '10.10.2.0/24'

@description('CIDR za subnet u kojem će biti load balancer/NAT gateway (javni subnet)')
param publicSubnetPrefix string = '10.10.10.0/24'

@description('CIDR za subnet za Private Endpoint')
param privateEndpointSubnetPrefix string = '10.10.3.0/24'

@description('Naziv virtualne mreže')
param vnetName string = 'mean-vnet'

@description('Naziv subnetova')
param appSubnetName string = 'app-subnet'
param dbSubnetName string = 'db-subnet'
param publicSubnetName string = 'public-subnet'
param privateEndpointSubnetName string = 'private-endpoint-subnet'

// Prvo kreiramo VNet bez subnetova (najmodularniji pristup)
resource vnet 'Microsoft.Network/virtualNetworks@2024-07-01' = {
  name: vnetName
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [vnetAddressPrefix]
    }
    // Subnetovi se kreiraju kao posebni resursi ispod
  }
}


// NSG-ovi su sada direktno dodeljeni subnetovima kroz definiciju VNet resursa iznad.
// Ovaj pristup je preporučen u modernim Bicep/ARM šablonima i olakšava održavanje i čitljivost.


// Svaki subnet je poseban resource, sa parent: vnet
resource appSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-07-01' = {
  name: appSubnetName
  parent: vnet
  properties: {
    addressPrefix: appSubnetPrefix
    delegations: [
      {
        name: 'webapp-delegation'
        properties: {
          serviceName: 'Microsoft.Web/serverFarms'
        }
      }
    ]
    networkSecurityGroup: {
      id: appNsg.id
    }
  }
}

resource dbSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-07-01' = {
  name: dbSubnetName
  parent: vnet
  properties: {
    addressPrefix: dbSubnetPrefix
    networkSecurityGroup: {
      id: dbNsg.id
    }
  }
}

resource publicSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-07-01' = {
  name: publicSubnetName
  parent: vnet
  properties: {
    addressPrefix: publicSubnetPrefix
    networkSecurityGroup: {
      id: publicNsg.id
    }
  }
}

resource privateEndpointNsg 'Microsoft.Network/networkSecurityGroups@2024-07-01' = {
  name: 'private-endpoint-nsg'
  location: location
  properties: {
    securityRules: [
      // Po potrebi dodaj pravila, ali za App Service Private Endpoint nije potrebno ništa posebno
    ]
  }
}

resource privateEndpointSubnet 'Microsoft.Network/virtualNetworks/subnets@2024-07-01' = {
  name: privateEndpointSubnetName
  parent: vnet
  properties: {
    addressPrefix: privateEndpointSubnetPrefix
    privateEndpointNetworkPolicies: 'Disabled' // Omogućava Private Endpoint u ovom subnetu
    networkSecurityGroup: {
      id: privateEndpointNsg.id
    }
  }
}

// Network Security Group za app subnet (dozvoljava HTTP/HTTPS iz public subnet-a, zabranjuje sve ostalo)
resource appNsg 'Microsoft.Network/networkSecurityGroups@2024-07-01' = {
  name: 'app-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'Allow-HTTP-From-Public'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: publicSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: appSubnetPrefix
          destinationPortRange: '80'
        }
      }
      {
        name: 'Allow-HTTPS-From-Public'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: publicSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: appSubnetPrefix
          destinationPortRange: '443'
        }
      }
      // Outbound pravila za cloud-native workload
      {
        name: 'Allow-Outbound-Internet-443'
        properties: {
          priority: 200
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: appSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: 'Internet'
          destinationPortRange: '443'
        }
      }
      {
        name: 'Allow-Outbound-Internet-80'
        properties: {
          priority: 210
          direction: 'Outbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: appSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: 'Internet'
          destinationPortRange: '80'
        }
      }
      // Azure Network Watcher (za NSG flow logs, monitoring, troubleshooting)
      {
        name: 'Allow-Outbound-NetworkWatcher'
        properties: {
          priority: 220
          direction: 'Outbound'
          access: 'Allow'
          protocol: '*'
          sourceAddressPrefix: appSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: 'AzureCloud'
          destinationPortRange: '*'
        }
      }
      // (Opcionalno) Ako koristiš privatni ACR, možeš dodati pravilo ka njegovoj IP adresi ili FQDN-u
      // {
      //   name: 'Allow-Outbound-ACR-Private'
      //   properties: {
      //     priority: 230
      //     direction: 'Outbound'
      //     access: 'Allow'
      //     protocol: 'Tcp'
      //     sourceAddressPrefix: appSubnetPrefix
      //     sourcePortRange: '*'
      //     destinationAddressPrefix: '<ACR_IP_or_FQDN>'
      //     destinationPortRange: '443'
      //   }
      // }
    ]
  }
}

// NSG za db subnet (dozvoljava pristup samo iz app subnet-a, zabranjuje sve ostalo)
resource dbNsg 'Microsoft.Network/networkSecurityGroups@2024-07-01' = {
  name: 'db-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'Allow-From-App-Subnet'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: appSubnetPrefix
          sourcePortRange: '*'
          destinationAddressPrefix: dbSubnetPrefix
          destinationPortRange: '*'
        }
      }
    ]
  }
}

// NSG za public subnet (dozvoljava HTTP/HTTPS iz interneta, zabranjuje sve ostalo)
resource publicNsg 'Microsoft.Network/networkSecurityGroups@2024-07-01' = {
  name: 'public-nsg'
  location: location
  properties: {
    securityRules: [
      {
        name: 'Allow-All-Inbound-From-Internet'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourceAddressPrefix: 'Internet'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

// Outputi za povezivanje sa drugim modulima
// Output-i sada koriste direktno id svakog subnet resursa
output vnetId string = vnet.id
output appSubnetId string = appSubnet.id
output dbSubnetId string = dbSubnet.id
output publicSubnetId string = publicSubnet.id
output privateEndpointSubnetId string = privateEndpointSubnet.id
