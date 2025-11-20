# --- PROVIDER SETUP ---
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

# --- DATA SOURCES (AMI Lookup Fix) ---
# FIX: Using a specific, recent, and guaranteed AMI ID for Amazon Linux 2 (HVM) to resolve lookup errors
data "aws_ami" "amazon_linux_2" {
  most_recent = true
  owners      = ["137112412989"] # AWS official EKS/AL2 owner ID

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# --- NETWORKING (VPC, Subnets, Gateway) ---
resource "aws_vpc" "techcorp_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "TechCorp-VPC"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.techcorp_vpc.id

  tags = {
    Name = "TechCorp-IGW"
  }
}

# Public Subnets (For ALB and Bastion Host)
resource "aws_subnet" "public" {
  count             = 2
  vpc_id            = aws_vpc.techcorp_vpc.id
  cidr_block        = cidrsubnet(aws_vpc.techcorp_vpc.cidr_block, 8, count.index + 1) # 10.0.1.0/24, 10.0.2.0/24
  availability_zone = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name = "TechCorp-Public-Subnet-${count.index + 1}"
  }
}

# Private Subnets (For Web and DB Servers)
resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.techcorp_vpc.id
  cidr_block        = cidrsubnet(aws_vpc.techcorp_vpc.cidr_block, 8, count.index + 3) # 10.0.3.0/24, 10.0.4.0/24
  availability_zone = data.aws_availability_zones.available.names[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name = "TechCorp-Private-Subnet-${count.index + 1}"
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# NAT Gateway and EIP
resource "aws_eip" "nat_eip" {
  vpc = true
  tags = {
    Name = "TechCorp-NAT-EIP"
  }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.public[0].id

  tags = {
    Name = "TechCorp-NAT-GW"
  }
  depends_on = [aws_internet_gateway.igw]
}

# --- ROUTE TABLES ---
# Public Route Table (IGW for internet access)
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.techcorp_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "TechCorp-Public-RT"
  }
}

# Private Route Table (NAT GW for outbound access)
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.techcorp_vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "TechCorp-Private-RT"
  }
}

# Route Table Associations
resource "aws_route_table_association" "public_assoc" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table_association" "private_assoc" {
  count          = length(aws_subnet.private)
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private_rt.id
}


# --- SECURITY GROUPS ---
resource "aws_security_group" "bastion_sg" {
  vpc_id = aws_vpc.techcorp_vpc.id
  name   = "TechCorp-Bastion-SG"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_ip] # Your IP
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "Bastion-SG" }
}

resource "aws_security_group" "alb_sg" {
  vpc_id = aws_vpc.techcorp_vpc.id
  name   = "TechCorp-ALB-SG"

  # Allow HTTP/HTTPS access from anywhere
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "ALB-SG" }
}

resource "aws_security_group" "web_sg" {
  vpc_id = aws_vpc.techcorp_vpc.id
  name   = "TechCorp-Web-SG"

  # Allow HTTP/HTTPS access from ALB
  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }
  ingress {
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }

  # Allow SSH from Bastion Host only
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "Web-SG" }
}

resource "aws_security_group" "db_sg" {
  vpc_id = aws_vpc.techcorp_vpc.id
  name   = "TechCorp-DB-SG"

  # Allow MySQL (3306) from Web Security Group
  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.web_sg.id]
  }

  # Allow SSH from Bastion Host only
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "DB-SG" }
}


# --- EC2 INSTANCES ---
# Bastion Host
resource "aws_instance" "bastion" {
  ami           = data.aws_ami.amazon_linux_2.id
  instance_type = var.bastion_instance_type
  subnet_id     = aws_subnet.public[0].id
  key_name      = var.key_pair_name
  security_groups = [aws_security_group.bastion_sg.id]
  associate_public_ip_address = true

  tags = {
    Name = "TechCorp-Bastion-Host"
  }
}

# Web Servers
resource "aws_instance" "web" {
  count         = 2
  ami           = data.aws_ami.amazon_linux_2.id
  instance_type = var.web_instance_type
  subnet_id     = aws_subnet.private[count.index].id
  key_name      = var.key_pair_name
  security_groups = [aws_security_group.web_sg.id]
  user_data     = file("${path.module}/user_data/web_server_setup.sh")

  tags = {
    Name = "TechCorp-Web-Server-${count.index + 1}"
  }
}

# Database Server
resource "aws_instance" "db" {
  ami           = data.aws_ami.amazon_linux_2.id
  instance_type = var.db_instance_type
  subnet_id     = aws_subnet.private[0].id # Place DB in one private subnet
  key_name      = var.key_pair_name
  security_groups = [aws_security_group.db_sg.id]
  user_data     = file("${path.module}/user_data/db_server_setup.sh")

  tags = {
    Name = "TechCorp-DB-Server"
  }
}

# --- APPLICATION LOAD BALANCER (ALB) ---
resource "aws_lb" "techcorp_alb" {
  name               = "techcorp-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = [for s in aws_subnet.public : s.id]

  enable_deletion_protection = false

  tags = {
    Name = "TechCorp-ALB"
  }
}

# Target Group (HTTP on port 80)
resource "aws_lb_target_group" "web_tg" {
  name        = "techcorp-web-tg"
  port        = 80
  protocol    = "HTTP"
  vpc_id      = aws_vpc.techcorp_vpc.id
  target_type = "instance"

  health_check {
    path                = "/"
    port                = "traffic-port"
    protocol            = "HTTP"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
    matcher             = "200"
  }
}

# Attach Web Instances to Target Group
resource "aws_lb_target_group_attachment" "web_attach" {
  count            = length(aws_instance.web)
  target_group_arn = aws_lb_target_group.web_tg.arn
  target_id        = aws_instance.web[count.index].id
  port             = 80
}

# HTTP Listener on Port 80
resource "aws_lb_listener" "http_listener" {
  load_balancer_arn = aws_lb.techcorp_alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web_tg.arn
  }
}