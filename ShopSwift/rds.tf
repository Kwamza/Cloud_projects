# DB subnet group: RDS needs subnets in >= 2 AZs so it can place the primary
# and (if enabled) a standby for failover. We reuse the 1a + 1b subnets.
resource "aws_db_subnet_group" "orders" {
  name       = "shopswift-orders-subnets"
  subnet_ids = [data.aws_subnet.selected.id, data.aws_subnet.selected_b.id]

  tags = {
    Project = "ShopSwift"
    Tier    = "database"
  }
}

# Security group: allow PostgreSQL (5432) IN only from the app instances.
# Same pattern as the EFS SG - reference the app SG, not a CIDR block.
resource "aws_security_group" "rds" {
  name        = "shopswift-rds-sg"
  description = "Allow PostgreSQL from ShopSwift app instances only"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description     = "PostgreSQL from app SG"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Project = "ShopSwift" }
}

resource "aws_db_instance" "orders" {
  identifier     = "shopswift-orders"
  engine         = "postgres"
  engine_version = "16"
  instance_class = "db.t3.micro" # free-tier eligible

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = "shopswift"
  username = "shopswift_admin"

  # RDS generates the master password and stores it in AWS Secrets Manager.
  # You retrieve it from Secrets Manager when you need it.
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.orders.name
  vpc_security_group_ids = [aws_security_group.rds.id]

  # Demo settings - tuned for a learning project, NOT production:
  multi_az            = false # true in prod for automatic failover
  publicly_accessible = false # never expose a DB to the internet
  skip_final_snapshot = true  # don't keep a snapshot on destroy (demo only)
  deletion_protection = false # allow terraform destroy (turn ON in prod)

  tags = {
    Project = "ShopSwift"
    Tier    = "database"
    Purpose = "transactional-orders"
  }
}