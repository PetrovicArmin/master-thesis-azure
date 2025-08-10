# 🎓 Master Thesis: Azure MEAN Stack Infrastructure

A comprehensive study of Infrastructure as Code (IaC) implementation for MEAN stack applications on Microsoft Azure, focusing on modularity, monitoring, and CI/CD best practices.

## 📁 Project Structure

```
master-thesis/
├── 📁 .github/workflows/    # CI/CD pipelines
│   └── full-stack-ci-cd.yml # Smart deployment workflow
├── 📁 applications/         # Application source code
│   └── 📁 mean-docker/      # Full-stack MEAN application
├── 📁 infrastructure/       # Infrastructure as Code
│   ├── 📁 bicep/           # Azure Bicep templates
│   │   ├── 📁 modules/     # Reusable infrastructure modules
│   │   ├── 📁 applications/ # App-specific templates
│   │   └── main.bicep      # Main orchestration
│   ├── 📁 scripts/         # Deployment utilities
│   └── 📁 docs/           # Infrastructure documentation
└── 📁 master-teza-txt/     # Thesis documentation
```

## 🎯 Key Features

### 🏗️ Infrastructure as Code
- **Modular Bicep Templates**: Reusable, composable infrastructure modules
- **Azure Best Practices**: Following Azure Well-Architected Framework
- **Security**: Managed identities, Key Vault integration, WAF protection

### 📊 Monitoring & Observability
- **Application Insights**: Full-stack monitoring and telemetry
- **Log Analytics**: Centralized logging and querying
- **Diagnostic Settings**: Comprehensive resource monitoring
- **Alert Rules**: Proactive issue detection

### 🚀 CI/CD Pipeline
- **Smart Deployment**: Conditional builds based on file changes
- **Multi-Environment**: Support for development and production
- **Security**: Service principal authentication with minimal permissions
- **Efficiency**: Docker layer caching and parallel jobs

### 🔧 Application Architecture
- **Backend**: Node.js/Express API with MongoDB
- **Frontend**: Angular SPA with responsive design
- **Containerization**: Docker with Azure Container Registry
- **Load Balancing**: Application Gateway with SSL termination

## 🚀 Quick Start

### Prerequisites
- Azure subscription with appropriate permissions
- GitHub repository with secrets configured
- Azure CLI installed locally

### 1. Setup Infrastructure
```bash
# Navigate to infrastructure
cd infrastructure/scripts/

# Validate permissions
./validate-deployment-permissions.sh

# Deploy via CI/CD or manually
az deployment group create \
  --resource-group <resource-group> \
  --template-file ../bicep/main.bicep \
  --parameters location="West Europe"
```

### 2. Local Development
```bash
# Navigate to application
cd applications/mean-docker/

# Start local environment
docker-compose up -d

# Access application
open http://localhost:4200
```

### 3. CI/CD Deployment
- Push to `main` branch triggers full deployment
- Push to `develop` branch triggers development deployment
- Conditional building based on changed components

## 📖 Documentation

- [Infrastructure Overview](infrastructure/README.md)
- [Application Guide](applications/README.md)
- [Monitoring Setup](infrastructure/docs/monitoring-README.md)
- [Permission Configuration](infrastructure/docs/monitoring-permissions.md)
- [GitHub Secrets Setup](infrastructure/docs/github-secrets-setup.md)

## 🔍 Research Focus

This thesis explores:
- **Modularity in IaC**: Best practices for reusable Bicep templates
- **Monitoring Integration**: Comprehensive observability strategies
- **CI/CD Optimization**: Efficient deployment pipelines
- **Azure Security**: Identity management and access control
- **Cost Optimization**: Resource sizing and scaling strategies

## 🏆 Architecture Highlights

### Modular Design
- Separation of concerns in infrastructure components
- Reusable modules across different environments
- Clear dependency management

### Security First
- Managed identities for service authentication
- Key Vault for secrets management
- Application Gateway with WAF protection
- Least privilege access principles

### Monitoring Excellence
- End-to-end application monitoring
- Infrastructure health tracking
- Custom dashboards and alerting
- Performance optimization insights

## 🤝 Contributing

This is an academic research project. For questions or discussions about the implementation, please refer to the documentation or create an issue.

## 📄 License

Academic research project - see institution guidelines.

---
*Master Thesis Project - Infrastructure as Code for MEAN Stack Applications on Azure*
