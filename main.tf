###############################################################################
# VPC
###############################################################################
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "tfc-actions-demo"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "tfc-actions-demo"
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.subnet_cidr
  map_public_ip_on_launch = true
  availability_zone       = "${var.aws_region}a"

  tags = {
    Name = "tfc-actions-demo-public"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "tfc-actions-demo-public"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

###############################################################################
# Security Group – allow SSH inbound (optional) and all outbound
###############################################################################
resource "aws_security_group" "instance" {
  name_prefix = "tfc-actions-demo-"
  description = "Allow SSH and all egress"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "tfc-actions-demo"
  }
}

###############################################################################
# Look up the latest Amazon Linux 2023 AMI
###############################################################################
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

###############################################################################
# EC2 Instance
###############################################################################
resource "aws_instance" "this" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.instance.id]

  tags = var.instance_tags

  lifecycle {
    ignore_changes = []
  }
}

###############################################################################
# Reboot the instance whenever its tags change
#
# terraform_data watches var.instance_tags via triggers_replace.
# When any tag value changes Terraform replaces this resource, which fires the
# local-exec provisioner to reboot the EC2 instance via the AWS CLI.
###############################################################################
resource "terraform_data" "reboot_on_tag_change" {
  triggers_replace = var.instance_tags

  provisioner "local-exec" {
    command = "aws ec2 reboot-instances --instance-ids ${aws_instance.this.id} --region ${var.aws_region}"
  }

  depends_on = [aws_instance.this]
}
