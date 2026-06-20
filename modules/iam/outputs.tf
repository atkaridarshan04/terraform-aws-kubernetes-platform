output "ebs_csi_role_arn" {
  description = "ARN of the IAM role used by the EBS CSI driver via Pod Identity"
  value       = module.ebs_csi_pod_identity.arn
}
