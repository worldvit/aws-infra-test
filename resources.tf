# resources.tf

#--------------------------------
# VPC & Networking
#--------------------------------
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  instance_tenancy     = "default"

  tags = merge(var.common_tags, {
    Name = "main-vpc"
  })
}

resource "aws_subnet" "main" {
  for_each = var.subnets

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.az
  map_public_ip_on_launch = each.value.is_public

  tags = merge(var.common_tags, {
    Name = "main-${each.key}"
  })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags = merge(var.common_tags, {
    Name = "main-igw"
  })
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags = merge(var.common_tags, {
    Name = "main-nat-eip"
  })
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.main["subnet-a-1"].id # Public Subnet에 위치해야 함

  tags = merge(var.common_tags, {
    Name = "main-nat-gw"
  })

  depends_on = [aws_internet_gateway.main]
}

#--------------------------------
# Routing
#--------------------------------

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(var.common_tags, {
    Name = "public-rt"
  })
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.main.id
  }

  tags = merge(var.common_tags, {
    Name = "private-rt"
  })
}

resource "aws_route_table_association" "main" {
  for_each = var.subnets

  subnet_id      = aws_subnet.main[each.key].id
  route_table_id = each.value.associate_to_public_rt ? aws_route_table.public.id : aws_route_table.private.id
}

#--------------------------------
# Security Groups
#--------------------------------

resource "aws_security_group" "web_sg" {
  name        = "web-server-sg"
  description = "Allow dynamic inbound traffic"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name = "web-sg"
  })
}

resource "aws_security_group_rule" "inbound_traffic" {
  for_each = toset([for port in var.inbound_ports : tostring(port)])

  type              = "ingress"
  from_port         = each.value # for_each가 set이므로 each.key와 each.value는 동일합니다.
  to_port           = each.value
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.web_sg.id
}

resource "aws_security_group" "db_sg" {
  name        = "database-sg"
  description = "Allow MariaDB traffic from the web server"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "MariaDB/MySQL from web-sg"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name = "db-sg"
  })
}

resource "aws_security_group" "monitoring_sg" {
  name        = "monitoring-sg"
  description = "Allow traffic from monitoring systems"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Prometheus Node Exporter from Monitoring Server"
    from_port   = 9100
    to_port     = 9100
    protocol    = "tcp"
    cidr_blocks = [var.monitoring_ip]
  }

  tags = merge(var.common_tags, {
    Name = "monitoring-sg"
  })
}


#--------------------------------
# EC2 Instances
#--------------------------------

resource "aws_instance" "web_server" {
  ami           = var.instance_ami
  instance_type = var.instance_type
  subnet_id     = aws_subnet.main["subnet-a-1"].id # Public Subnet
  vpc_security_group_ids = [
    aws_security_group.web_sg.id,
    aws_security_group.monitoring_sg.id
  ]
  associate_public_ip_address = true
  source_dest_check           = true

  user_data = <<-EOT
    #!/bin/bash
    sudo apt-get update -y
    sudo apt-get install -y nginx
    sudo systemctl start nginx
    sudo systemctl enable nginx
    echo '<h1>Hello from Terraform on Ubuntu!</h1>' | sudo tee /var/www/html/index.html
  EOT

  tags = merge(var.common_tags, {
    Name = "WebServer - ${var.instance_type}"
  })
}

resource "aws_instance" "database_server" {
  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.main["subnet-a-2"].id # Private Subnet
  vpc_security_group_ids      = [
    aws_security_group.db_sg.id,
    aws_security_group.monitoring_sg.id
  ]
  associate_public_ip_address = false
  source_dest_check           = true

   user_data = <<-EOT
    #!/bin/bash
    sudo apt-get update -y
    sudo apt-get install -y mariadb-server
    sudo systemctl start mariadb
    sudo systemctl enable mariadb
  EOT

  tags = merge(var.common_tags, {
    Name = "Database Server (dev)"
  })
}

resource "aws_instance" "batch_server" {
  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.main["subnet-b-2"].id # Private Subnet
  vpc_security_group_ids      = [aws_security_group.monitoring_sg.id]
  associate_public_ip_address = false
  source_dest_check           = true

  tags = merge(var.common_tags, {
    Name = "Batch-Processing-Server"
  })
}