data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"] # Excludes "minimal" variant
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "app" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = "t3.micro"
  subnet_id                   = data.aws_subnet.selected.id
  vpc_security_group_ids      = [aws_security_group.app.id]
  iam_instance_profile        = aws_iam_instance_profile.ssm.name
  associate_public_ip_address = true

  # Requirement #2: the OS / root volume — block storage, gp3
  root_block_device {
    volume_size = 8
    volume_type = "gp3"
    tags = {
      Name    = "shopswift-app-root"
      Project = "ShopSwift"
    }
  }

  tags = {
    Name    = "shopswift-app"
    Project = "ShopSwift"
    Tier    = "compute"
  }
}

# Second instance in a DIFFERENT AZ - to prove EFS spans AZs
resource "aws_instance" "app_b" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = "t3.micro"
  subnet_id                   = data.aws_subnet.selected_b.id
  vpc_security_group_ids      = [aws_security_group.app.id]
  iam_instance_profile        = aws_iam_instance_profile.ssm.name
  associate_public_ip_address = true

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
  }

  tags = {
    Name    = "shopswift-app-b"
    Project = "ShopSwift"
    Tier    = "compute"
  }
}

# A SEPARATE EBS volume for logs — note it pins to the instance's AZ
resource "aws_ebs_volume" "logs" {
  availability_zone = data.aws_subnet.selected.availability_zone
  size              = 5
  type              = "gp3"

  tags = {
    Name    = "shopswift-app-logs"
    Project = "ShopSwift"
    Purpose = "application-logs"
  }
}

resource "aws_volume_attachment" "logs" {
  device_name = "/dev/xvdf" # Ignored because Nitro-based instances attach over NVMe
  volume_id   = aws_ebs_volume.logs.id
  instance_id = aws_instance.app.id
}