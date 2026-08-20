module "vpc" {
  source         = "../../modules/vpc"
  vpc_cidr_block = local.vpc_cidr_block
  azs            = local.azs
  cluster_name   = local.eks_cluster_name
  tags           = local.tags
}

module "eks" {
  source                  = "../../modules/eks"
  cluster_name            = local.eks_cluster_name
  cluster_version         = local.eks_cluster_version
  endpoint_public_access  = local.endpoint_public_access
  endpoint_private_access = local.endpoint_private_access

  vpc_id                   = module.vpc.vpc_id
  private_subnet_ids       = module.vpc.private_subnets
  control_plane_subnet_ids = module.vpc.intra_subnets

  enable_cluster_creator_admin_permissions = local.enable_cluster_creator_admin_permissions
  kms_key_administrators                   = local.kms_key_administrators
  node_capacity_type                       = local.node_capacity_type
  node_instance_types                      = local.node_instance_types

  enabled_log_types = local.enabled_log_types

  tags = local.tags
}

module "iam" {
  source       = "../../modules/iam"
  cluster_name = local.eks_cluster_name
  tags         = local.tags

  depends_on = [module.eks]
}

module "helm" {
  source = "../../modules/helm"

  cluster_name = local.eks_cluster_name
  aws_region   = local.aws_region

  depends_on = [module.eks, module.iam]
}
