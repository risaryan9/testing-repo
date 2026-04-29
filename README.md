# acme-infra

Infrastructure-as-code repository for the Acme platform.

## Overview

This repo contains the Terraform configuration, Kubernetes manifests, and CI/CD
pipelines used to provision and operate the Acme production environment on AWS.

## Layout

```
.
├── terraform/         # AWS infrastructure (VPC, EC2, RDS, S3, EKS, Lambda, ...)
├── k8s/               # Kubernetes manifests for workloads
├── docker/            # Dockerfiles for application images
├── scripts/           # Operational helper scripts
└── .github/workflows/ # CI/CD pipelines
```

## Getting started

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

## Requirements

- Terraform >= 1.5
- AWS CLI configured with credentials
- kubectl
- Docker

## Environments

| Environment | Region    | Account      |
|-------------|-----------|--------------|
| production  | us-east-1 | 123456789012 |
| staging     | us-east-1 | 123456789013 |

## Owners

Platform team — `#platform` on Slack.
