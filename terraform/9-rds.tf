# Create RDS mới
resource "aws_db_instance" "main" {
  identifier              = "main-rds"
  engine                  = "postgres"
  engine_version          = "17"
  instance_class          = "db.t3.micro"
  allocated_storage       = 20
  username                = "postgres"
  db_name                 = "postgres"
  manage_master_user_password = true
  port                    = 5432
  publicly_accessible     = true
  skip_final_snapshot     = true
  db_subnet_group_name    = aws_db_subnet_group.main.name
  vpc_security_group_ids  = [aws_security_group.rds_public.id]
  tags = {
    Name = "main-rds"
  }
}

resource "aws_security_group" "rds_public" {
  name        = "rds-public-sg"
  description = "Allow public access to RDS"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 5432
    to_port     = 5432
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
    Name = "rds-public-sg"
  }
}