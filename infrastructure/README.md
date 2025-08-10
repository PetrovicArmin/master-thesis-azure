# 🏗️ Infrastructure

This directory contains all infrastructure-related components for the MEAN stack application deployment on Azure.

## 📁 Structure

```
infrastructure/
├── 📁 bicep/                 # Infrastructure as Code (Bicep templates)
│   ├── 📁 modules/           # Reusable Bicep modules
│   │   ├── 📁 compute/       # Compute resources (App Services, etc.)
│   │   ├── 📁 data/          # Database resources (MongoDB, etc.)
│   │   ├── 📁 identity/      # Identity and access management
│   │   ├── 📁 monitoring/    # Monitoring and diagnostics
│   │   ├── 📁 network/       # Networking (VNet, Application Gateway)
│   │   └── 📁 storage/       # Storage (ACR, Key Vault)
│   ├── 📁 applications/      # Application-specific templates
│   │   ├── 📁 backend/       # Backend application infrastructure
│   │   └── 📁 frontend/      # Frontend application infrastructure
│   └── main.bicep           # Main orchestration template
├── 📁 scripts/              # Deployment and utility scripts
└── 📁 docs/                 # Infrastructure documentation
```

## 🚀 Quick Start

1. **Deploy Infrastructure**: Use `main.bicep` from the `bicep/` directory
2. **Validate Permissions**: Run scripts from `scripts/` directory
3. **Check Documentation**: Review guides in `docs/` directory

## 📖 Key Components

### Bicep Modules
- **Network**: VNet, subnets, Application Gateway with WAF
- **Data**: MongoDB container instances with persistent storage
- **Identity**: Service principals and managed identities
- **Monitoring**: Application Insights, Log Analytics, diagnostic settings
- **Storage**: Azure Container Registry, Key Vault

### Applications
- **Backend**: Node.js API infrastructure with monitoring
- **Frontend**: Angular application infrastructure with CDN

### Scripts
- Permission validation
- Monitoring tests
- Deployment helpers

## 🔗 Related
- [Applications](../applications/) - Application source code and configurations
- [CI/CD Pipeline](../.github/workflows/) - Automated deployment workflows
