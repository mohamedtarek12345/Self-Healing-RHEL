# Terraform variables for the RHEL 9 Self-Healing Lab
variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.medium"
}

variable "key_name" {
  description = "Existing EC2 key pair name used by the RHEL image's default user"
  type        = string
  validation {
    condition     = length(trimspace(var.key_name)) > 0
    error_message = "key_name must identify an existing EC2 key pair."
  }
}

variable "allowed_ssh_cidr" {
  description = "Trusted IPv4 CIDRs allowed to SSH. Set this to your current public IP /32 or a trusted VPN range."
  type        = list(string)
  validation {
    condition     = length(var.allowed_ssh_cidr) > 0 && alltrue([for cidr in var.allowed_ssh_cidr : can(cidrhost(cidr, 0)) && cidr != "0.0.0.0/0"])
    error_message = "Provide at least one valid, restricted IPv4 CIDR; 0.0.0.0/0 is not allowed."
  }
}

variable "prometheus_cidr" {
  description = "Private monitoring CIDRs allowed to access Node Exporter. Empty disables remote metrics ingress."
  type        = list(string)
  default     = []
  validation {
    condition     = alltrue([for cidr in var.prometheus_cidr : can(cidrhost(cidr, 0)) && cidr != "0.0.0.0/0"])
    error_message = "Prometheus CIDRs must be valid and must not be 0.0.0.0/0."
  }
}

variable "disk_size" {
  description = "Root disk size in GB"
  type        = number
  default     = 20
  validation {
    condition     = var.disk_size >= 20
    error_message = "disk_size must be at least 20 GB."
  }
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "lab"
}

variable "use_elastic_ip" {
  description = "Whether to associate an Elastic IP"
  type        = bool
  default     = false
}
