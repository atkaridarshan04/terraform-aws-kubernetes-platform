# AWS Kubernetes Platform

A production-ready EKS platform built with Terraform, using managed node groups, AWS-native networking, and Kubernetes Gateway API for ingress.

## Architecture Overview

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./docs/assets/architecture-dark.svg">
  <img src="./docs/assets/architecture-light.svg" alt="Architecture: A Kubernetes cluster across two zones, with one way in and automatic HTTPS">
</picture>

[Open the diagram in full size](./docs/assets/architecture-full.png)

### Subnets

```mermaid
flowchart TD
    Internet(["Internet"]) --> NLB["NLB"]

    subgraph AWS["AWS Account"]
        subgraph AZ1["AZ-1"]
            direction TB
            PubSub1["Public Subnet<br/>NAT GW"]
            PrivSub1["Private Subnet<br/>Nodes / Pods"]
            IntraSub1["Intra Subnet<br/>Control Plane ENI"]
            PubSub1 ~~~ PrivSub1 ~~~ IntraSub1
        end
        subgraph AZ2["AZ-2"]
            direction TB
            PubSub2["Public Subnet"]
            PrivSub2["Private Subnet<br/>Nodes / Pods"]
            IntraSub2["Intra Subnet<br/>Control Plane ENI"]
            PubSub2 ~~~ PrivSub2 ~~~ IntraSub2
        end
        NLB --> PrivSub1
        NLB --> PrivSub2
    end
```

- The NLB is internet-facing and gets an ENI in **both** AZs' public subnets (`kubernetes.io/role/elb` is tagged on every public subnet), then forwards to node/pod targets in the private subnets.

## Traffic Flow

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
  dev/        — dev environment (ON_DEMAND t3.medium, single NAT)
  prod/       — prod environment (ON_DEMAND t3.large, per-AZ NAT) - own state, own backend.hcl

kubernetes/
  cert-manager/   — ClusterIssuer manifest
  gateway/        — GatewayClass, Gateway, and example HTTPRoute manifests
  app/            — demo nginx Deployment + Service the example HTTPRoute routes to
```

## Pod IAM Permissions (EKS Pod Identity)

All addon IAM roles use **EKS Pod Identity**. The `eks-pod-identity-agent` addon is installed on the cluster and handles credential injection automatically.

| Component      | Namespace   | Service Account       | Permissions              |
|----------------|-------------|-----------------------|--------------------------|
| EBS CSI Driver | kube-system | ebs-csi-controller-sa | AmazonEBSCSIDriverPolicy |

## Node Groups

| Parameter           | Dev           | Prod          |
|---------------------|---------------|---------------|
| Capacity type       | ON_DEMAND     | ON_DEMAND     |
| Instance type       | t3.medium     | t3.large      |
| Min / Max / Desired | 2 / 5 / 2     | 2 / 5 / 2     |
| Disk size           | 30 GB         | 30 GB         |
| AMI                 | AL2023 x86_64 | AL2023 x86_64 |

Both are set per-environment in that environment's `locals.tf`
(`node_capacity_type`/`node_instance_types`), passed through to
`modules/eks` as variables - not hardcoded in the module itself.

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

Steps below use `environment/dev` - swap in `environment/prod` (and its own
`backend.hcl`/state key) to run the same steps there; the two are
independent state, independent clusters, run separately.

### 0. Bootstrap remote state

One-time, with your own admin-level AWS credentials - creates the S3 bucket
Terraform's state lives in. `backend.hcl.example` is a template, not a
working config (backend blocks can't reference variables, so this can't be
wired up automatically):

```bash
aws s3api create-bucket --bucket <your-unique-bucket-name> --region ap-south-1 \
  --create-bucket-configuration LocationConstraint=ap-south-1
aws s3api put-bucket-versioning --bucket <your-unique-bucket-name> \
  --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket <your-unique-bucket-name> \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-public-access-block --bucket <your-unique-bucket-name> \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

cd environment/dev
cp backend.hcl.example backend.hcl   # then edit: set bucket to <your-unique-bucket-name>
```

`backend.hcl` (unlike `backend.hcl.example`) is gitignored - it's
account-specific config, not a template. `use_lockfile = true` in it is
Terraform >= 1.10's native S3 locking; no DynamoDB table needed.

### 1. Provision infrastructure

```bash
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

### 2. Configure kubectl

```bash
aws eks update-kubeconfig --name <cluster-name> --region ap-south-1
```

Works immediately for whoever ran `apply` (`enable_cluster_creator_admin_permissions`
grants exactly that one identity an EKS access entry). Being an IAM admin
elsewhere is not the same thing - if a different person/role needs kubectl
access later, grant them their own entry explicitly:

```bash
aws eks create-access-entry --cluster-name <cluster-name> \
  --principal-arn <their IAM user/role ARN> --type STANDARD
aws eks associate-access-policy --cluster-name <cluster-name> \
  --principal-arn <their IAM user/role ARN> \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --access-scope type=cluster
```

### 3. Install Gateway API CRDs

The Gateway API CRDs are not distributed as a Helm chart. Install them directly from the upstream release:

```bash
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.1/standard-install.yaml
```

cert-manager was already installed by `terraform apply` in step 1, before
these CRDs existed - it only checks for Gateway API support once, at
startup, so it needs restarting now that they're actually present:

```bash
kubectl rollout restart deployment cert-manager -n cert-manager
kubectl rollout status deployment cert-manager -n cert-manager
```

Skip this and the `cert-manager.io/cluster-issuer` annotation on
`gateway.yaml` in step 5 is silently ignored - no error, no Certificate
object ever created, nothing to debug.

### 4. Apply cert-manager ClusterIssuer

Edit `kubernetes/cert-manager/cluster-issuer.yaml` — set your email address, then:

```bash
kubectl apply -f kubernetes/cert-manager/cluster-issuer.yaml
```

### 5. Apply the GatewayClass and Gateway

```bash
kubectl apply -f kubernetes/gateway/gatewayclass.yaml
kubectl apply -f kubernetes/gateway/gateway.yaml
```

Edit `kubernetes/gateway/gateway.yaml` first — set the `https` listener's `hostname` to your real domain (cert-manager needs it to know what to request a certificate for).

Get the NLB hostname assigned by AWS:

```bash
kubectl get gateway platform-gateway -n envoy-gateway-system
```

### 6. Create a CNAME record

In your DNS provider, create:

```
myapp.example.com  →  CNAME  →  <nlb-hostname>.elb.ap-south-1.amazonaws.com
```

### 7. Deploy the demo app and its HTTPRoute

`kubernetes/app/nginx-demo.yaml` is a plain nginx Deployment + Service (`my-app-service`) that
`kubernetes/gateway/httproute-example.yaml` routes to. Use them as a template for your own app —
swap the image/Service, and the hostname/Service name in the HTTPRoute.

```bash
kubectl apply -f kubernetes/app/nginx-demo.yaml
kubectl apply -f kubernetes/gateway/httproute-example.yaml
```

cert-manager already requested the certificate when you applied the Gateway in step 5 — it
finishes issuing once the CNAME from step 6 resolves (Let's Encrypt has to reach
`http://<your-domain>/.well-known/acme-challenge/...` to complete the HTTP-01 challenge).

### 8. Verify

```bash
# GatewayClass is accepted by Envoy Gateway
kubectl get gatewayclass envoy-gateway

# Gateway is Programmed and has an address (the NLB hostname)
kubectl get gateway platform-gateway -n envoy-gateway-system -o wide

# Certificate has issued (READY=True) — can take a few minutes after DNS propagates
kubectl get certificate -n envoy-gateway-system

# HTTPRoute is accepted and attached to the Gateway
kubectl get httproute my-app -n default -o wide

# Demo app pods are running
kubectl get pods -l app=my-app

# End-to-end check once DNS + cert are ready
curl -v https://<your-domain>
```

If `Certificate` stays `READY=False`, it's almost always DNS — confirm the CNAME resolves
(`dig <your-domain>`) before checking further; cert-manager retries automatically.
