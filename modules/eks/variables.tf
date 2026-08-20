variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where the cluster will be deployed"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for worker nodes and pods"
  type        = list(string)
}

variable "control_plane_subnet_ids" {
  description = "Intra subnet IDs for control plane ENIs"
  type        = list(string)
  default     = []
}

variable "endpoint_public_access" {
  description = "Whether the EKS API server endpoint is publicly accessible"
  type        = bool
}

variable "endpoint_private_access" {
  description = "Whether the EKS API server endpoint is accessible within the VPC"
  type        = bool
}

variable "endpoint_public_access_cidrs" {
  description = "CIDR blocks allowed to reach the public EKS API server endpoint"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "node_capacity_type" {
  description = "Capacity type for the general node group: SPOT or ON_DEMAND"
  type        = string
  default     = "ON_DEMAND"
}

variable "node_instance_types" {
  description = "Instance types for the general node group"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "enabled_log_types" {
  description = "List of EKS control plane log types to enable"
  type        = list(string)

  default = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler"
  ]
}

variable "enable_cluster_creator_admin_permissions" {
  description = "Grant the Terraform caller admin access to the cluster via EKS Access Entries"
  type        = bool
  default     = true
}

variable "kms_key_administrators" {
  description = "IAM ARNs granted admin permissions on the KMS key used for secret encryption"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
}
