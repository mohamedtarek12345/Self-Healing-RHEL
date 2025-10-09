# Terraform configuration for deploying RHEL 9 Self-Healing Lab on AWS

terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Data source for latest RHEL 9 AMI
data "aws_ami" "rhel9" {
  most_recent = true
  owners      = ["309956199498"] # Red Hat's official AWS account

  filter {
    name   = "name"
    values = ["RHEL-9.*_HVM-*-x86_64-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Security Group
resource "aws_security_group" "rhel9_selfheal" {
  name        = "rhel9-selfheal-sg"
  description = "Security group for RHEL 9 Self-Healing Lab"

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_ssh_cidr
  }

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Cockpit"
    from_port   = 9090
    to_port     = 9090
    protocol    = "tcp"
    cidr_blocks = var.allowed_ssh_cidr
  }

  ingress {
    description = "Node Exporter"
    from_port   = 9100
    to_port     = 9100
    protocol    = "tcp"
    cidr_blocks = var.prometheus_cidr
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "rhel9-selfheal-sg"
    Project     = "RHEL9-SelfHealing-Lab"
    Environment = var.environment
  }
}

# EC2 Instance
resource "aws_instance" "rhel9_selfheal" {
  ami           = data.aws_ami.rhel9.id
  instance_type = var.instance_type
  key_name      = var.key_name

  vpc_security_group_ids = [aws_security_group.rhel9_selfheal.id]

  user_data = file("${path.module}/../../configs/user-data")

  root_block_device {
    volume_size = var.disk_size
    volume_type = "gp3"
  }

  tags = {
    Name        = "rhel9-selfheal-${var.environment}"
    Project     = "RHEL9-SelfHealing-Lab"
    Environment = var.environment
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Elastic IP (optional)
resource "aws_eip" "rhel9_selfheal" {
  count    = var.use_elastic_ip ? 1 : 0
  instance = aws_instance.rhel9_selfheal.id

  tags = {
    Name        = "rhel9-selfheal-eip"
    Project     = "RHEL9-SelfHealing-Lab"
    Environment = var.environment
  }
}

# Outputs
output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.rhel9_selfheal.id
}

output "public_ip" {
  description = "Public IP address"
  value       = var.use_elastic_ip ? aws_eip.rhel9_selfheal[0].public_ip : aws_instance.rhel9_selfheal.public_ip
}

output "private_ip" {
  description = "Private IP address"
  value       = aws_instance.rhel9_selfheal.private_ip
}

output "ssh_command" {
  description = "SSH command to connect"
  value       = "ssh admin@${var.use_elastic_ip ? aws_eip.rhel9_selfheal[0].public_ip : aws_instance.rhel9_selfheal.public_ip}"
}

output "health_url" {
  description = "Health check URL"
  value       = "http://${var.use_elastic_ip ? aws_eip.rhel9_selfheal[0].public_ip : aws_instance.rhel9_selfheal.public_ip}/health"
}

output "metrics_url" {
  description = "Node Exporter metrics URL"
  value       = "http://${var.use_elastic_ip ? aws_eip.rhel9_selfheal[0].public_ip : aws_instance.rhel9_selfheal.public_ip}:9100/metrics"
}
