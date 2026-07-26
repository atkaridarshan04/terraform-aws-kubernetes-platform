output "ebs_csi_role_arn" {
  description = "ARN of the IAM role used by the EBS CSI driver via Pod Identity"
  value       = module.ebs_csi_pod_identity.arn
}

output "aws_load_balancer_controller_role_arn" {
  description = "ARN of the IAM role used by the AWS Load Balancer Controller via Pod Identity"
  value       = module.aws_load_balancer_controller_pod_identity.arn
}
