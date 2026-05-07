# tfc-actions-demo

Terraform configuration that deploys a single Linux EC2 instance into a new VPC on AWS.

## Features

- Creates a VPC with a public subnet, internet gateway, and route table.
- Launches an Amazon Linux 2023 EC2 instance.
- **Automatically reboots the instance** whenever `instance_tags` are changed and `terraform apply` is run (via `terraform_data` + `aws ec2 reboot-instances`).

## Authentication

Set the following environment variables before running Terraform:

```bash
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_REGION="us-east-1"           # optional – defaults to us-east-1
```

## Usage

```bash
terraform init
terraform plan
terraform apply
```

To trigger a reboot, change a tag value:

```bash
terraform apply -var 'instance_tags={"Name":"new-name","Environment":"dev"}'
```

## Inputs

| Variable | Description | Default |
|---|---|---|
| `aws_region` | AWS region | `us-east-1` |
| `vpc_cidr` | VPC CIDR block | `10.0.0.0/16` |
| `subnet_cidr` | Public subnet CIDR | `10.0.1.0/24` |
| `instance_type` | EC2 instance type | `t3.micro` |
| `instance_tags` | Tags for the EC2 instance (tag changes trigger a reboot) | `{ Name = "tfc-actions-demo" }` |

## Outputs

| Output | Description |
|---|---|
| `vpc_id` | VPC ID |
| `instance_id` | EC2 instance ID |
| `instance_public_ip` | Public IP of the instance |
