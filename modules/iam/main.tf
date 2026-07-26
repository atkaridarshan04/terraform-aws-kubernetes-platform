module "ebs_csi_pod_identity" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "~> 6.0"

  name            = "${var.cluster_name}-ebs-csi-role"
  use_name_prefix = false

  trust_policy_permissions = {
    AllowPodIdentityToAssume = {
      actions = ["sts:AssumeRole", "sts:TagSession"] # Both required for EKS Pod Identity
      principals = [{
        type        = "Service"
        identifiers = ["pods.eks.amazonaws.com"]
      }]
    }
  }

  policies = {
    AmazonEBSCSIDriverPolicy = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
  }

  tags = var.tags
}

resource "aws_eks_pod_identity_association" "ebs_csi" {
  cluster_name    = var.cluster_name
  namespace       = "kube-system"
  service_account = "ebs-csi-controller-sa"
  role_arn        = module.ebs_csi_pod_identity.arn
}

# --------------------------------------------------------------------
# AWS Load Balancer Controller
# Required for the "aws-load-balancer-*" Service annotations used by
# Envoy Gateway (modules/helm) — without it those annotations are a
# silent no-op under the legacy in-tree cloud provider.
# --------------------------------------------------------------------

resource "aws_iam_policy" "aws_load_balancer_controller" {
  name   = "${var.cluster_name}-aws-load-balancer-controller-policy"
  policy = file("${path.module}/iam-policy-alb-controller.json")
  tags   = var.tags
}

module "aws_load_balancer_controller_pod_identity" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "~> 6.0"

  name            = "${var.cluster_name}-aws-lb-controller-role"
  use_name_prefix = false

  trust_policy_permissions = {
    AllowPodIdentityToAssume = {
      actions = ["sts:AssumeRole", "sts:TagSession"]
      principals = [{
        type        = "Service"
        identifiers = ["pods.eks.amazonaws.com"]
      }]
    }
  }

  policies = {
    AWSLoadBalancerControllerIAMPolicy = aws_iam_policy.aws_load_balancer_controller.arn
  }

  tags = var.tags
}

resource "aws_eks_pod_identity_association" "aws_load_balancer_controller" {
  cluster_name    = var.cluster_name
  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"
  role_arn        = module.aws_load_balancer_controller_pod_identity.arn
}
