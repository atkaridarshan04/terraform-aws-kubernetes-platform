# AWS Kubernetes Platform

A production-ready EKS platform built with Terraform, using managed node groups, AWS-native networking, and Kubernetes Gateway API for ingress.

## Architecture Overview

```
                        ┌─────────────────────────────────────────┐
                        │              AWS Account                 │
                        │                                         │
                        │   ┌─────────────┐  ┌─────────────┐    │
                        │   │Public Subnet│  │Public Subnet│    │
                        │   │   (AZ-1)    │  │   (AZ-2)    │    │
                        │   │  NAT GW     │  │             │    │
                        │   └──────┬──────┘  └─────────────┘    │
  Internet ─────────────────► NLB  │                             │
                        │   └──────┼──────────────────┐          │
                        │          │                  │          │
                        │   ┌──────▼──────┐  ┌────────▼────┐    │
                        │   │Private Sub  │  │Private Sub  │    │
                        │   │  Nodes/Pods │  │  Nodes/Pods │    │
                        │   │   (AZ-1)    │  │   (AZ-2)    │    │
                        │   └─────────────┘  └─────────────┘    │
                        │                                         │
                        │   ┌─────────────┐  ┌─────────────┐    │
                        │   │ Intra Sub   │  │ Intra Sub   │    │
                        │   │Control Plane│  │Control Plane│    │
                        │   │   (AZ-1)    │  │   (AZ-2)    │    │
                        │   └─────────────┘  └─────────────┘    │
                        └─────────────────────────────────────────┘
```

## Traffic Flow

```
User → CNAME record (myapp.example.com → NLB hostname)
            ↓
       NLB (TCP passthrough — does not touch TLS)
            ↓
       Envoy Gateway pod (TLS terminated here using cert-manager cert)
            ↓
       Your app pod
```

- NLB is automatically provisioned by AWS when Envoy Gateway creates its `LoadBalancer` Service
- TLS terminated **inside the cluster** by Envoy using a cert-manager certificate
- Certificates issued and auto-renewed by cert-manager via Let's Encrypt
- DNS: create a **CNAME** record in your DNS provider pointing your domain to the NLB hostname

## Stack

| Layer          | Component                                     |
|----------------|-----------------------------------------------|
| Infrastructure | Terraform                                     |
| Kubernetes     | EKS (managed node groups, AL2023)             |
| Networking     | VPC with public / private / intra subnets     |
| Ingress        | Kubernetes Gateway API + Envoy Gateway        |
| TLS            | cert-manager + Let's Encrypt                  |
| DNS            | Manual CNAME or ExternalDNS (planned)         |
| Storage        | EBS CSI Driver                                |
| GitOps         | ArgoCD (planned)                              |
| IAM            | EKS Pod Identity                              |

## Module Structure

```
modules/
  vpc/        — VPC, subnets, NAT gateway, subnet tags
  eks/        — EKS cluster, managed node groups, addons
  iam/        — IAM roles + Pod Identity associations
  helm/       — Helm chart installs (Envoy Gateway, cert-manager)

environment/
  dev/        — dev environment (SPOT nodes, single NAT)
  prod/       — prod environment (ON_DEMAND nodes, per-AZ NAT)

kubernetes/
  cert-manager/   — ClusterIssuer manifest
  gateway/        — Gateway and example HTTPRoute manifests
```

## Pod IAM Permissions (EKS Pod Identity)

All addon IAM roles use **EKS Pod Identity**. The `eks-pod-identity-agent` addon is installed on the cluster and handles credential injection automatically.

| Component      | Namespace   | Service Account       | Permissions              |
|----------------|-------------|-----------------------|--------------------------|
| EBS CSI Driver | kube-system | ebs-csi-controller-sa | AmazonEBSCSIDriverPolicy |

## Node Groups

| Parameter           | Dev           | Prod          |
|---------------------|---------------|---------------|
| Capacity type       | SPOT          | ON_DEMAND     |
| Instance type       | t3.medium     | t3.medium     |
| Min / Max / Desired | 2 / 5 / 2     | 2 / 5 / 2     |
| Disk size           | 30 GB         | 30 GB         |
| AMI                 | AL2023 x86_64 | AL2023 x86_64 |

## EKS Addons

| Addon                  | Purpose                                            |
|------------------------|----------------------------------------------------|
| coredns                | Cluster DNS                                        |
| kube-proxy             | Network rules on nodes                             |
| vpc-cni                | Pod networking (assigns VPC IPs to pods)           |
| eks-pod-identity-agent | Injects AWS credentials into pods via Pod Identity |
| aws-ebs-csi-driver     | Persistent volume support (EBS)                    |

## Prerequisites

- Terraform `>= 1.10`
- AWS CLI configured with permissions to create EKS, VPC, IAM resources
- `kubectl` for post-provisioning manifest apply

## Deployment

### 1. Provision infrastructure

```bash
cd environment/dev
terraform init
terraform plan
terraform apply
```

### 2. Configure kubectl

```bash
aws eks update-kubeconfig --name <cluster-name> --region ap-south-1
```

### 3. Install Gateway API CRDs

The Gateway API CRDs are not distributed as a Helm chart. Install them directly from the upstream release:

```bash
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml
```

### 4. Apply cert-manager ClusterIssuer

Edit `kubernetes/cert-manager/cluster-issuer.yaml` — set your email address, then:

```bash
kubectl apply -f kubernetes/cert-manager/cluster-issuer.yaml
```

### 5. Apply the Gateway

```bash
kubectl apply -f kubernetes/gateway/gateway.yaml
```

Get the NLB hostname assigned by AWS:

```bash
kubectl get gateway platform-gateway -n envoy-gateway-system
```

### 6. Create a CNAME record

In your DNS provider, create:

```
myapp.example.com  →  CNAME  →  <nlb-hostname>.elb.ap-south-1.amazonaws.com
```

### 7. Deploy your app with an HTTPRoute

Use `kubernetes/gateway/httproute-example.yaml` as a template.
cert-manager will automatically issue a Let's Encrypt certificate for the hostname on first request.

```bash
kubectl apply -f kubernetes/gateway/httproute-example.yaml
```
