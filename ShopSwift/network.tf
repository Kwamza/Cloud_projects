data "aws_vpc" "default" {
    default = true
}

data "aws_subnets" "default" {
    filter {
        name   = "vpc-id"
        values = [data.aws_vpc.default.id]
    }

    filter {
        name  = "availability-zone"
        values = ["us-east-1a"]
    }
}

#Pin to ONE subnet so we know the instance's AZ(For EBS to watch)
data "aws_subnet" "selected" {
    id = element(tolist(data.aws_subnets.default.ids), 0)
}

data "aws_subnets" "default_b" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "availability-zone"
    values = ["us-east-1b"]
  }
}

data "aws_subnet" "selected_b" {
  id = element(tolist(data.aws_subnets.default_b.ids), 0)
}

resource "aws_security_group" "app" {
    name        = "shopswift-app-sg"
    description = "Shopswift app - outbound only, for SSM"
    vpc_id      = data.aws_vpc.default.id

    egress {
        description = "All outbound (SSM talks to AWS over HTTPS)"
        from_port   = 0
        to_port     = 0
        protocol    = "-1"
        cidr_blocks = ["0.0.0.0/0"]
    }

    tags = { Project = "Shopswift"}
}