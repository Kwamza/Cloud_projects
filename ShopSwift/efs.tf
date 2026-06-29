# The shared file system itself - lives at the REGION level, not an AZ
resource "aws_efs_file_system" "shared" {
  creation_token = "shopswift-shared"
  encrypted      = true

  tags = {
    Name    = "shopswift-shared-docs"
    Project = "ShopSwift"
    Purpose = "shared-config-and-product-manuals"
  }
}

# Security group: allow NFS (port 2049) IN from the app instances
resource "aws_security_group" "efs" {
  name        = "shopswift-efs-sg"
  description = "Allow NFS from ShopSwift app instances"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description     = "NFS from app SG"
    from_port       = 2049
    to_port         = 2049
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

# A mount target in EACH AZ - this is the per-AZ entry point into the file system
resource "aws_efs_mount_target" "a" {
  file_system_id  = aws_efs_file_system.shared.id
  subnet_id       = data.aws_subnet.selected.id     # us-east-1a
  security_groups = [aws_security_group.efs.id]
}

resource "aws_efs_mount_target" "b" {
  file_system_id  = aws_efs_file_system.shared.id
  subnet_id       = data.aws_subnet.selected_b.id    # us-east-1b
  security_groups = [aws_security_group.efs.id]
}