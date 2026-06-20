variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "azs" {
  description = "List of availability zones"
  type        = list(string)
}

variable "tags" {
  description = "Common tags to be applied to all resources"
  type        = map(string)
}

variable "cluster_name" {
  description = "Name of Kubernetes Cluster"
  type        = string
}
