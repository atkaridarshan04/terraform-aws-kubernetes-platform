output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "vpc_cidr_blocks" {
  description = "CIDR block of the VPC"
  value       = module.vpc.vpc_cidr_block
}

output "public_subnets" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnets
}

output "private_subnets" {
  description = "Private subnet IDs (nodes/pods)"
  value       = module.vpc.private_subnets
}

output "intra_subnets" {
  description = "Intra subnet IDs (control plane ENIs)"
  value       = module.vpc.intra_subnets
}
