terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 4.67.0"
    }
  }

  required_version = ">= 1.4.2"
}

provider "aws" {
  default_tags {
    tags = local.tags
  }
}

data "aws_ec2_managed_prefix_list" "allow_list_ingress" {
    filter {
        name = "prefix-list-name"
        values = ["allow_list_ingress"]
    }
}

data "aws_availability_zones" "available" {}

locals {
  vpc_cidr         = "10.50.0.0/16"
  azs = slice(data.aws_availability_zones.available.names, 0, 3)

  public_subnet_cidrs = [
    for idx in range(length(local.azs)) :
    cidrsubnet(local.vpc_cidr, 8, idx + 1) 
  ]

  private_subnet_cidrs = [
    for idx in range(length(local.azs)) :
    cidrsubnet(local.vpc_cidr, 8, idx + 101) 
  ]

  tags = {
    Service = "otel-demo"
  }
}

### VPC  #######################################################

resource "aws_vpc" "vpc" {
  cidr_block           = local.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = {
    Name = "${var.pj_name}_vpc"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.vpc.id
  tags = {
    Name = "${var.pj_name}_igw"
  }
}

resource "aws_subnet" "public_subnet" {
  count = 3
  vpc_id                  = aws_vpc.vpc.id
  cidr_block              = local.public_subnet_cidrs[count.index]
  availability_zone       = local.azs[count.index]
  tags = {
    Name = "${var.pj_name}_public_subnet"
    "kubernetes.io/role/elb" = "1"
  }
}

resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.vpc.id
  tags = {
    Name = "${var.pj_name}_public_rt"
  }
}

resource "aws_route" "public_igw" {
  route_table_id         = aws_route_table.public_rt.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id
}

resource "aws_route_table_association" "public_assoc" {
  count = length(aws_subnet.public_subnet)

  route_table_id = aws_route_table.public_rt.id
  subnet_id      = aws_subnet.public_subnet[count.index].id
}

resource "aws_subnet" "private_subnet" {
  count = 3
  vpc_id                  = aws_vpc.vpc.id
  cidr_block              = local.private_subnet_cidrs[count.index]
  availability_zone       = local.azs[count.index]
  tags = {
    Name = "${var.pj_name}_private_subnet"
  }
}

resource "aws_route_table" "private_rt" {
    vpc_id = aws_vpc.vpc.id
    tags = {
    Name = "${var.pj_name}_demo_private_rt"
  }
}

resource "aws_route" "private_nat" {
  route_table_id         = aws_route_table.private_rt.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_nat_gateway.nat.id
}

resource "aws_route_table_association" "private_assoc" {
  count = length(aws_subnet.private_subnet)

  route_table_id = aws_route_table.private_rt.id
  subnet_id      = aws_subnet.private_subnet[count.index].id
}

### NAT  #######################################################
resource "aws_eip" "nat" {}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public_subnet[0].id

  tags = {
    Name = "EKS NAT"
  }

  depends_on = [aws_internet_gateway.igw]
}

### EKS  #######################################################

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = "${var.pj_name}-cluster"
  kubernetes_version = "1.33"

  # Optional
  endpoint_public_access = true

  # Optional: Adds the current caller identity as an administrator via cluster access entry
  enable_cluster_creator_admin_permissions = true

  compute_config = {
    enabled    = true
    node_pools = ["general-purpose"]
  }

  vpc_id     = aws_vpc.vpc.id
  subnet_ids = aws_subnet.private_subnet[*].id

  tags = {
    Environment = "dev"
    Terraform   = "true"
  }
}