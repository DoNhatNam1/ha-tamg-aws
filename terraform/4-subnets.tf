resource "aws_subnet" "private_zone1" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.0.0/25"      # 126 IPs
  availability_zone = local.zone1

  tags = {
    "Name"                                                 = "${local.env}-private-${local.zone1}"
    "kubernetes.io/role/internal-elb"                      = "1"
    "kubernetes.io/cluster/${local.env}-${local.eks_name}" = "owned"
  }
}

resource "aws_subnet" "private_zone2" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.0.128/25"    # 126 IPs
  availability_zone = local.zone2

  tags = {
    "Name"                                                 = "${local.env}-private-${local.zone2}"
    "kubernetes.io/role/internal-elb"                      = "1"
    "kubernetes.io/cluster/${local.env}-${local.eks_name}" = "owned"
  }
}

resource "aws_subnet" "public_zone1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/26"        # 62 IPs
  availability_zone       = local.zone1
  map_public_ip_on_launch = true

  tags = {
    "Name"                                                 = "${local.env}-public-${local.zone1}"
    "kubernetes.io/role/elb"                               = "1"
    "kubernetes.io/cluster/${local.env}-${local.eks_name}" = "owned"
  }
}

resource "aws_subnet" "public_zone2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.64/26"       # 62 IPs
  availability_zone       = local.zone2
  map_public_ip_on_launch = true

  tags = {
    "Name"                                                 = "${local.env}-public-${local.zone2}"
    "kubernetes.io/role/elb"                               = "1"
    "kubernetes.io/cluster/${local.env}-${local.eks_name}" = "owned"
  }
}

resource "aws_subnet" "rds_public_zone1" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.128/26"
  availability_zone       = local.zone1
  map_public_ip_on_launch = true

  tags = {
    "Name" = "${local.env}-rds-public-${local.zone1}"
  }
}

resource "aws_subnet" "rds_public_zone2" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.192/26"
  availability_zone       = local.zone2
  map_public_ip_on_launch = true

  tags = {
    "Name" = "${local.env}-rds-public-${local.zone2}"
  }
}

resource "aws_db_subnet_group" "main" {
  name       = "main-db-subnet-group"
  subnet_ids = [
    aws_subnet.rds_public_zone1.id,
    aws_subnet.rds_public_zone2.id
  ]
  tags = {
    Name = "main-db-subnet-group"
  }
}