module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "${var.tags.Project}-${var.tags.Environment}-vpc"
  cidr = var.vpc_cidr_block

  azs             = var.azs
  private_subnets = [for k, v in var.azs : cidrsubnet(var.vpc_cidr_block, 4, k)]
  public_subnets  = [for k, v in var.azs : cidrsubnet(var.vpc_cidr_block, 8, k + 48)]
  intra_subnets   = [for k, v in var.azs : cidrsubnet(var.vpc_cidr_block, 8, k + 52)]

  enable_nat_gateway = true
  single_nat_gateway = var.tags.Environment == "dev" ? true : false

  # Allows AWS to automatically discover the correct subnets when provisioning load balancers.
  public_subnet_tags = {
    "kubernetes.io/role/elb"                    = 1
    "kubernetes.io/cluster/${var.cluster_name}" = "shared" # Implies that the subnet is shared with this Kubernetes cluster.
  }
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb"           = 1
    "kubernetes.io/cluster/${var.cluster_name}" = "shared"
  }


  # Ensure public subnets auto-assign public IPs
  map_public_ip_on_launch = true


  tags = var.tags
}
