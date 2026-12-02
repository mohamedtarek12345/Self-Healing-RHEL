# Terraform configuration for deploying the RHEL 9 Self-Healing Lab on AWS
terraform {
  required_version = ">= 1.3.0"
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

data "aws_ami" "rhel9" {
  most_recent = true
  owners      = ["309956199498"]
  filter {
    name   = "name"
    values = ["RHEL-9.*_HVM-*-x86_64-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "rhel9_selfheal" {
  name        = "rhel9-selfheal-${var.environment}"
  description = "Security group for RHEL 9 Self-Healing Lab"

  ingress {
    description = "SSH from trusted CIDRs only"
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

  dynamic "ingress" {
    for_each = var.prometheus_cidr
    content {
      description = "Node Exporter from trusted monitoring network"
      from_port   = 9100
      to_port     = 9100
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "rhel9-selfheal-${var.environment}"
    Project     = "RHEL9-SelfHealing-Lab"
    Environment = var.environment
  }
}

resource "aws_instance" "rhel9_selfheal" {
  ami                         = data.aws_ami.rhel9.id
  instance_type               = var.instance_type
  key_name                    = var.key_name
  vpc_security_group_ids      = [aws_security_group.rhel9_selfheal.id]
  user_data                   = file("${path.module}/../../configs/user-data")
  user_data_replace_on_change = true
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }
  root_block_device {
    volume_size = var.disk_size
    volume_type = "gp3"
    encrypted   = true
  }
  tags = {
    Name        = "rhel9-selfheal-${var.environment}"
    Project     = "RHEL9-SelfHealing-Lab"
    Environment = var.environment
  }
}

resource "aws_eip" "rhel9_selfheal" {
  count    = var.use_elastic_ip ? 1 : 0
  instance = aws_instance.rhel9_selfheal.id
  domain   = "vpc"
  tags = {
    Name        = "rhel9-selfheal-eip"
    Project     = "RHEL9-SelfHealing-Lab"
    Environment = var.environment
  }
}

locals {
  public_ip = var.use_elastic_ip ? aws_eip.rhel9_selfheal[0].public_ip : aws_instance.rhel9_selfheal.public_ip
}

output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.rhel9_selfheal.id
}
output "public_ip" {
  description = "Public IP address"
  value       = local.public_ip
}
output "private_ip" {
  description = "Private IP address"
  value       = aws_instance.rhel9_selfheal.private_ip
}
output "ssh_command" {
  description = "SSH command; use the default login user for the selected RHEL AMI"
  value       = "ssh ec2-user@${local.public_ip}"
}
output "health_url" {
  description = "HTTP liveness endpoint"
  value       = "http://${local.public_ip}/health"
}
output "metrics_url" {
  description = "Node Exporter is loopback-only by default; configure a private authenticated scrape path before exposing it"
  value       = "http://127.0.0.1:9100/metrics (instance-local)"
}
