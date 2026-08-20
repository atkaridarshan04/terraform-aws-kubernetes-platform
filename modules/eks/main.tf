module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = var.cluster_name
  kubernetes_version = var.cluster_version

  # "API" mode uses EKS Access Entries only (no aws-auth ConfigMap). Recommended for new clusters.
  authentication_mode                      = "API"
  enable_cluster_creator_admin_permissions = var.enable_cluster_creator_admin_permissions

  # enable_irsa defaults to true (not set here) - every addon role in this
  # project uses EKS Pod Identity instead, so the OIDC provider this
  # creates has nothing using it today. Left on deliberately (not a bug)
  # so IRSA is available if a future addon needs it without a second apply.

  vpc_id                   = var.vpc_id
  subnet_ids               = var.private_subnet_ids
  control_plane_subnet_ids = var.control_plane_subnet_ids # Intra subnets for control plane ENIs

  endpoint_public_access       = var.endpoint_public_access
  endpoint_private_access      = var.endpoint_private_access
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs

  # Valid log types: "api", "audit", "authenticator", "controllerManager", "scheduler"
  enabled_log_types = var.enabled_log_types

  # Creates a customer-managed KMS key for encrypting Kubernetes secrets (etcd encryption at rest)
  create_kms_key         = true
  kms_key_administrators = var.kms_key_administrators

  addons = {
    coredns = {
      most_recent = true
    }
    kube-proxy = {
      most_recent = true
    }
    vpc-cni = {
      most_recent = true
    }
    eks-pod-identity-agent = {
      most_recent = true
    }
    aws-ebs-csi-driver = {
      most_recent = true
    }
  }

  # --------------------------------------------------------------------
  # Managed Node Groups
  # --------------------------------------------------------------------

  eks_managed_node_groups = {
    general = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = var.node_instance_types
      capacity_type  = var.node_capacity_type

      min_size     = 2
      max_size     = 5
      desired_size = 2

      disk_size                  = 30
      use_custom_launch_template = false # Must be false to use the disk_size argument

      labels = {
        workload = "general"
      }

      update_config = {
        max_unavailable_percentage = 25
      }
    }
  }

  tags = var.tags
}
