variable "cluster_name" {
  description = "EKS cluster name — used to name IAM roles and scope pod identity associations"
  type        = string
}

variable "tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
}
