# ECS on EC2 with an Application Load Balancer, in Terraform

![Architecture](Diagram_Terraform_ECS.JPG)

Deploys a small Amazon ECS cluster on EC2 instances behind a public load balancer.

## What it creates

- A VPC (`10.0.0.0/16`) with two public subnets in two Availability Zones
- An Application Load Balancer, the only public entry point
- An Auto Scaling group of 2 to 4 EC2 instances from a launch template, on the ECS-optimized Amazon Linux 2023 image
- An ECS cluster, task definition, and service running two containers
- Security groups that let instances accept traffic from the load balancer only

## Usage

You need Terraform 1.5 or later and AWS credentials in your environment, for example from `aws configure` or `aws sso login`.

```sh
git clone https://github.com/idyakov/Terraform_AWS_ECS_cluster
cd Terraform_AWS_ECS_cluster
terraform init
terraform plan
terraform apply
```

The `load_balancer_ip` output is the address of the application. By default it serves the nginx welcome page.

To run your own image or allow SSH from one address:

```sh
terraform apply \
  -var 'ImageName=<account>.dkr.ecr.us-east-1.amazonaws.com/<repo>:<tag>' \
  -var 'key_name=my-key' \
  -var 'ssh_cidr=203.0.113.10/32'
```

All settings are in `variables.tf`.

These resources cost money while they run. Remove them with:

```sh
terraform destroy
```

## Changes in December 2026

The project dates from 2022. This update:

- replaced the launch configuration, which newer AWS accounts cannot create, with a launch template
- moved from Amazon Linux 2, now at end of life, to Amazon Linux 2023
- closed the instance ports that were open to the internet
- required IMDSv2 on the instances
- pinned the AWS provider version and added a validation workflow

## Limitations

The load balancer serves plain HTTP, and the instances run in public subnets. For production, add HTTPS with an ACM certificate, private subnets, and remote state.
