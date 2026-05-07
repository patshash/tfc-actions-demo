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
# HashiCorp base Ubuntu 24.04 AMI
###############################################################################
data "aws_ami" "hc-base-ubuntu-2404" {
  for_each = toset(["amd64", "arm64"])

  filter {
    name   = "name"
    values = [format("hc-base-ubuntu-2404-%s-*", each.value)]
  }

  filter {
    name   = "state"
    values = ["available"]
  }

  most_recent = true
  owners      = ["888995627335"] # ami-prod account
}

###############################################################################
# EC2 Instance
###############################################################################
resource "aws_instance" "this" {
  ami                    = data.aws_ami.hc-base-ubuntu-2404["amd64"].id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.instance.id]

  tags = var.instance_tags
}

###############################################################################
# Stop the instance whenever its tags change
#
# A terraform_data resource tracks the instance ID without creating a cycle.
# The action_trigger on terraform_data fires after_update (when tags drift
# causes a plan), invoking the stop action.
###############################################################################
resource "terraform_data" "instance_tags" {
  input = {
    instance_id = aws_instance.this.id
    tags        = var.instance_tags
  }

  lifecycle {
    action_trigger {
      events  = [after_update]
      actions = [action.aws_ec2_stop_instance.stop_on_tag_change]
    }
  }
}

action "aws_ec2_stop_instance" "stop_on_tag_change" {
  config {
    instance_id = terraform_data.instance_tags.output.instance_id
  }
}
