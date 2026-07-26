module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "${var.tags.Project}-${var.tags.Environment}-vpc"
  cidr = var.vpc_cidr_block

  azs = var.azs
  # Private subnets are /20 blocks (newbits=4), consuming index space 0-15 out of a
  # /16 sliced into /20s — i.e. up to 8 AZs' worth (k=0..7) before hitting offset 128.
  # Public/intra start at 128/192 (/24 offsets) so they never collide with private's
  # growth, unlike the old 48/52 offsets which overlapped once AZ count reached 4.
  private_subnets = [for k, v in var.azs : cidrsubnet(var.vpc_cidr_block, 4, k)]
  public_subnets  = [for k, v in var.azs : cidrsubnet(var.vpc_cidr_block, 8, k + 128)]
  intra_subnets   = [for k, v in var.azs : cidrsubnet(var.vpc_cidr_block, 8, k + 192)]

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
