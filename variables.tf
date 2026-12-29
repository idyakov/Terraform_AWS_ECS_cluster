variable "region" {
  type    = string
  default = "us-east-1"
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "aws_ecs_cluster" {
  type        = string
  description = "Name of the ECS cluster"
  default     = "main-cluster"
}

variable "ServiceName" {
  type    = string
  default = "Yourapp"
}

variable "key_name" {
  type        = string
  description = "Name of an existing EC2 key pair. Leave null to launch without SSH access."
  default     = null
}

variable "ssh_cidr" {
  type        = string
  description = "CIDR allowed to reach the instances over SSH, for example 203.0.113.10/32. Leave null to keep port 22 closed."
  default     = null
}

# Container image to run: a public image or your own from ECR
variable "ImageName" {
  type    = string
  default = "public.ecr.aws/nginx/nginx:stable"
}

variable "ContainerMemory" {
  type    = number
  default = 256
}
variable "PortNumber" {
  type    = number
  default = 80
}
variable "desired_count_services" {
  type    = number
  default = 2
}
variable "max" {
  description = "Maximum number of EC2 instances"
  type        = number
  default     = 4
}
variable "min" {
  description = "Minimum number of EC2 instances"
  type        = number
  default     = 2
}
variable "dsr" {
  description = "Desired number of EC2 instances"
  type        = number
  default     = 2
}
