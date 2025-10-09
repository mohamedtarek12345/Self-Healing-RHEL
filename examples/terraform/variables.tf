# Terraform variables for RHEL 9 Self-Healing Lab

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
  description = "Name of the SSH key pair"
  type        = string
}

variable "allowed_ssh_cidr" {
  description = "CIDR blocks allowed to SSH"
  type        = list(string)
  default     = ["0.0.0.0/0"] # Change to your IP for security
}

variable "prometheus_cidr" {
  description = "CIDR blocks allowed to access Prometheus metrics"
  type        = list(string)
  default     = ["0.0.0.0/0"] # Change to Prometheus server IP
}

variable "disk_size" {
  description = "Root disk size in GB"
  type        = number
  default     = 20
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "lab"
}

variable "use_elastic_ip" {
  description = "Whether to use Elastic IP"
  type        = bool
  default     = false
}
