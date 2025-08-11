# 🏗️ MEAN Stack Infrastructure as Code - Detailed Architecture Analysis

## 📋 Executive Summary

Implementirana je kompleksna **modular Infrastructure as Code (IaC)** arhitektura za MEAN stack aplikaciju na Microsoft Azure, koja demonstrira enterprise-level pristup cloud native deployment-u sa fokusom na **security, scalability, monitoring, i operacional excellence**.

## 🎯 Architecture Overview

### Core Design Principles
1. **Modular Design**: Svaki Bicep modul je nezavisan i reusable
2. **Security-First**: Private endpoints, managed identities, NSG rules
3. **Zero-Trust Networking**: Sva komunikacija je eksplicitno dozvoljena
4. **Comprehensive Monitoring**: End-to-end observability
5. **GitOps Ready**: Spreman za CI/CD automatizaciju

---

## 🔧 Infrastructure Components Deep Dive

### 1. **Network Layer** (`modules/network/network.bicep`)

**Purpose**: Fundamentalna mrežna arhitektura sa micro-segmentation

**Components**:
- **VNet**: `10.10.0.0/16` - glavna virtualna mreža
- **App Subnet**: `10.10.1.0/24` - backend/frontend App Services
- **DB Subnet**: `10.10.2.0/24` - Cosmos DB private connection
- **Public Subnet**: `10.10.10.0/24` - Application Gateway
- **Private Endpoint Subnet**: `10.10.3.0/24` - private connections

**Security Features**:
```
NSG Rules Implementation:
├── App Subnet NSG:
│   ├── Allow HTTP/HTTPS from Public Subnet only
│   ├── Allow outbound to Internet (443, 80)
│   └── Allow Azure Cloud services
├── DB Subnet NSG:
│   └── Allow access ONLY from App Subnet
└── Public Subnet NSG:
    └── Allow all inbound from Internet
```

**Innovation**: Subnet delegation za App Services omogućava VNet integration bez kompromitovanja security-ja.

### 2. **Data Layer** (`modules/data/db.bicep`)

**Purpose**: Cosmos DB sa MongoDB API kao managed database service

**Key Features**:
- **Cosmos DB**: MongoDB API 4.2, Standard tier
- **SSL Enforcement**: Port 10255 sa obaveznim SSL
- **Free Tier**: Cost optimization za development
- **Automated Secret Management**: Sve connection strings automatski u Key Vault

**Secrets Automation**:
```json
{
  "mongo-db-username": "dbuser",
  "mongo-db-host": "<cosmos-endpoint>",
  "mongo-db-port": "10255",
  "mongo-db-database": "contact_db",
  "mongo-db-parameters": "?ssl=true&retrywrites=false..."
}
```

**Security Model**: Access policies su automatski konfigurisane da samo deployer identity može pisati secrets.

### 3. **Storage & Registry** (`modules/storage/`)

#### Azure Container Registry (ACR)
- **Standard SKU**: Production-ready sa geo-replication
- **Managed Identity Access**: Zero-credential container pulls
- **Role Assignment**: AcrPull permissions za app identities

#### Key Vault
- **Secret Management**: Centralizovano za sve env varijable
- **Access Policies**: Granular permissions po application identity
- **HTTPS Endpoints**: Integrisano sa App Service Key Vault references

### 4. **Compute Layer** (Applications)

#### Backend (`applications/backend/backend.bicep`)

**Architecture**:
- **App Service Plan**: Linux, Standard S1, 3 instances (horizontal scaling)
- **Container**: Docker iz ACR sa automatskim deployment
- **Network**: **Private-only** access preko VNet integration
- **Identity**: Dual identity (System + User-assigned)

**Security Implementation**:
```
Backend Security Stack:
├── Public Network Access: DISABLED
├── HTTPS Only: Enforced
├── Private Endpoint: In dedicated subnet
├── ACR Authentication: Managed Identity
└── Key Vault Secrets: @Microsoft.KeyVault() references
```

**Environment Variables (12-Factor App)**:
```javascript
// Svi secrets se automatski mapiraju iz Key Vault
MONGO_DB_USERNAME -> @Microsoft.KeyVault(SecretUri=...)
MONGO_DB_PASSWORD -> @Microsoft.KeyVault(SecretUri=...)
API configuration, ports, environments...
```

#### Frontend (`applications/frontend/frontend.bicep`)

**Architecture**:
- **Separate App Service Plan**: S1, 1 instance (možda CDN later)
- **Public Access**: Enabled za user access
- **API Integration**: Koristi Application Gateway URL
- **Container**: Angular build iz ACR

**Smart Environment Mapping**:
```javascript
API_URL: Direktno Application Gateway FQDN (ne Key Vault)
Other secrets: Key Vault references
```

### 5. **Load Balancer & Gateway** (`modules/network/appgw.bicep`)

**Purpose**: Enterprise Application Gateway sa WAF capabilities

**Architecture**:
- **Public IP**: Static IP sa DNS label
- **Listeners**: HTTP (port 80) i HTTPS (port 443) ready
- **Backend Pool**: Private endpoint FQDN backend App Service
- **Health Probes**: `/health` endpoint monitoring
- **Autoscaling**: 1-2 instances based on load

**Traffic Flow**:
```
Internet → Public IP → Application Gateway → Backend Private Endpoint
```

**WAF Ready**: SKU podržava Web Application Firewall (Standard_v2/WAF_v2).

### 6. **Identity & Access Management** (`modules/identity/`)

**Deployer Identity**: 
- User-assigned managed identity za infrastructure deployment
- Permissions: Key Vault secrets write

**Application Identities**:
- **Backend Identity**: ACR pull + Key Vault access
- **Frontend Identity**: ACR pull + Key Vault access
- **System Identities**: Backup authentication za App Services

**Zero-Credential Architecture**: Nema stored passwords ili connection strings u kodu.

### 7. **Monitoring & Observability** (`modules/monitoring/`)

#### Shared Monitoring (`shared-monitoring.bicep`)
- **Log Analytics Workspace**: Centralizovani logs (5GB daily quota)
- **Application Insights**: Full-stack telemetry
- **Action Groups**: Email alerts configuration
- **Cost Control**: Retention policies i quota limits

#### App-Specific Monitoring (`app-monitoring.bicep`)
```
Backend Thresholds:
├── CPU: 80% (high performance expected)
├── Memory: 85%
├── Response Time: 3 seconds
└── HTTP 5xx: 3 errors (strict API monitoring)

Frontend Thresholds:
├── CPU: 70% (less intensive)
├── Memory: 80%
├── Response Time: 5 seconds (CDN tolerance)
└── HTTP 5xx: 5 errors (user experience focused)
```

#### Diagnostic Settings (`diagnostic-settings.bicep`)
- **App Service Logs**: HTTP logs, application logs, platform logs
- **Retention**: 30 days log retention
- **Integration**: Direct feed u Log Analytics

---

## 🔄 Data & Traffic Flow Analysis

### 1. **Deployment Flow**
```
1. GitHub Actions → Azure (Service Principal)
2. Bicep Template → ARM Template conversion
3. Resource creation order:
   ├── Identity & Network (parallel)
   ├── Storage (ACR, Key Vault)
   ├── Database → Secrets automation
   ├── Applications (backend private, frontend public)
   ├── Application Gateway → routing configuration
   └── Monitoring → telemetry setup
```

### 2. **Application Runtime Flow**
```
User Request Flow:
Internet → Application Gateway → Backend Private Endpoint → App Service
                              ↘ Frontend App Service ↗

Database Flow:
Backend App Service → VNet → Cosmos DB (MongoDB API)
                   ↘ Secrets → Key Vault ↗

Container Flow:
CI/CD → ACR push → App Service pull (Managed Identity)
```

### 3. **Monitoring Data Flow**
```
Application Telemetry:
App Services → Application Insights → Log Analytics
            ↘ Metrics → Azure Monitor Alerts → Action Groups → Email
            
Infrastructure Logs:
Azure Resources → Diagnostic Settings → Log Analytics → Queries/Dashboards
```

---

## 🏛️ Enterprise Architecture Patterns

### 1. **Microservices Ready**
- Svaki App Service je nezavisan microservice
- Shared infrastructure (networking, monitoring, secrets)
- Individual scaling i deployment

### 2. **Zero-Trust Security**
- Explicit allow networking rules
- Private endpoints za backend
- Managed identity authentication
- No hardcoded credentials

### 3. **GitOps Integration**
- Infrastructure as Code (reproducible)
- CI/CD pipeline integration
- Environment-specific parameters
- Automated testing i validation

### 4. **Cost Optimization**
- Shared App Service Plans moguć
- Log retention policies
- Free tier database za development
- Autoscaling configuration

### 5. **Operational Excellence**
- Comprehensive monitoring
- Automated alerting
- Health check endpoints
- Diagnostic logging

---

## 📊 Architecture Metrics

**Security Score**: ⭐⭐⭐⭐⭐
- Private backend, managed identities, NSG rules, Key Vault integration

**Scalability Score**: ⭐⭐⭐⭐⭐  
- Horizontal App Service scaling, Application Gateway autoscaling, Cosmos DB automatic scaling

**Maintainability Score**: ⭐⭐⭐⭐⭐
- Modular Bicep templates, clear separation of concerns, documented parameters

**Cost Efficiency Score**: ⭐⭐⭐⭐⭐
- Free tier database, shared resources, quota limits, retention policies

**Monitoring Score**: ⭐⭐⭐⭐⭐
- End-to-end observability, custom alerts, log analytics, application insights

---

**Ukupno**: Ovo je **enterprise-grade Infrastructure as Code implementation** koja demonstrira duboko razumevanje Azure arhitekture, security best practices, i cloud-native development patterns. Kood je spreman za production use i može poslužiti kao reference implementation za master rad o IaC metodologijama.
