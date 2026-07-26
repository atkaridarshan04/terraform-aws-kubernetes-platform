data "aws_availability_zones" "available" {}
data "aws_caller_identity" "current" {}

locals {
  project     = "my-demo"
  environment = "dev"
  aws_region  = "ap-south-1"

  vpc_cidr_block = "10.0.0.0/16"
  azs            = slice(data.aws_availability_zones.available.names, 0, 2) # Use only the first 2 AZs.

  eks_cluster_name    = "${local.project}-${local.environment}-eks-cluster"
  eks_cluster_version = "1.32"

  endpoint_public_access  = true
  endpoint_private_access = true

  # dev uses SPOT to save cost; a prod locals.tf should set this to "ON_DEMAND"
  node_capacity_type = "SPOT"

  enable_cluster_creator_admin_permissions = true

  # Add your Terraform/admin role or user ARN here once it exists — AWS validates
  # every principal in a KMS key policy at creation time, so a placeholder ARN
  # for a role/user that doesn't exist yet will fail the apply.
  kms_key_administrators = [
    "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root", # Account root — safety net
  ]

  enabled_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler"
  ]

  tags = {
    Project     = local.project
    Environment = local.environment
    ManagedBy   = "Terraform"
    Owner       = "Darshan Atkari"
  }
}
