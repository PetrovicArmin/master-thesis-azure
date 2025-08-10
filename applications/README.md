# 📱 Applications

This directory contains all application source code and related configurations.

## 📁 Structure

```
applications/
└── 📁 mean-docker/          # Full-stack MEAN application
    ├── 📁 api/              # Node.js/Express backend
    ├── 📁 frontend/         # Angular frontend
    ├── 📁 mongo/            # MongoDB configuration
    ├── 📁 loadbalancer/     # Nginx load balancer (local dev)
    ├── 📁 docs/             # Application documentation
    ├── docker-compose.yml   # Local development setup
    └── README.md           # Application-specific documentation
```

## 🚀 Quick Start

1. **Local Development**: Use docker-compose from `mean-docker/`
2. **Cloud Deployment**: Infrastructure templates in `../infrastructure/`
3. **CI/CD**: Automated workflows in `../.github/workflows/`

## 🔧 Technologies

- **Backend**: Node.js, Express.js, MongoDB
- **Frontend**: Angular, TypeScript
- **Containerization**: Docker, Azure Container Registry
- **Infrastructure**: Azure App Services, Application Gateway

## 🔗 Related
- [Infrastructure](../infrastructure/) - Azure infrastructure templates
- [CI/CD Pipeline](../.github/workflows/) - Automated deployment workflows
