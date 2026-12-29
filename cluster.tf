data "aws_availability_zones" "available" {
  state = "available"
}

# Always resolves to the current ECS-optimized Amazon Linux 2023 image
data "aws_ssm_parameter" "ecs_ami" {
  name = "/aws/service/ecs/optimized-ami/amazon-linux-2023/recommended/image_id"
}

# Network
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name = "cluster_main"
  }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.main.id
  tags = {
    Name = "cluster_main"
  }
}

resource "aws_route_table" "main_cluster" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }
}

resource "aws_route_table_association" "public_az1" {
  subnet_id      = aws_subnet.public_subnet_1.id
  route_table_id = aws_route_table.main_cluster.id
}

resource "aws_route_table_association" "public_az2" {
  subnet_id      = aws_subnet.public_subnet_2.id
  route_table_id = aws_route_table.main_cluster.id
}

resource "aws_subnet" "public_subnet_1" {
  availability_zone       = data.aws_availability_zones.available.names[0]
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.0.0/24"
  map_public_ip_on_launch = true
  tags = {
    Name = "cluster_main_az1"
  }
}

resource "aws_subnet" "public_subnet_2" {
  availability_zone       = data.aws_availability_zones.available.names[1]
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  tags = {
    Name = "cluster_main_az2"
  }
}

# The load balancer is the only public entry point
resource "aws_security_group" "alb" {
  name        = "ecs-alb"
  description = "HTTP from the internet to the load balancer"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Instances accept container traffic from the load balancer only
resource "aws_security_group" "ecs_instances" {
  name        = "ecs-instances"
  description = "Container ports from the load balancer, optional SSH"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "Dynamic container ports"
    from_port       = 32768
    to_port         = 65535
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  dynamic "ingress" {
    for_each = var.ssh_cidr == null ? [] : [var.ssh_cidr]
    content {
      description = "SSH"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Application Load Balancer
resource "aws_lb" "ecs_main" {
  name               = "ecs-alb-main"
  load_balancer_type = "application"
  subnets            = [aws_subnet.public_subnet_1.id, aws_subnet.public_subnet_2.id]
  security_groups    = [aws_security_group.alb.id]
  internal           = false
  tags = {
    Name    = "ecs_main"
    Project = "ecs_main"
  }
}

resource "aws_lb_target_group" "ecs_main" {
  name        = "target-group-ecs-main"
  port        = 80
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "instance"
}

resource "aws_lb_listener" "ecs_main" {
  load_balancer_arn = aws_lb.ecs_main.arn
  port              = "80"
  protocol          = "HTTP"
  default_action {
    target_group_arn = aws_lb_target_group.ecs_main.arn
    type             = "forward"
  }
}

resource "aws_ecs_cluster" "main_cluster" {
  name = var.aws_ecs_cluster
}

resource "aws_launch_template" "ecs_main" {
  name_prefix            = "ecs-main-"
  image_id               = data.aws_ssm_parameter.ecs_ami.value
  instance_type          = var.instance_type
  key_name               = var.key_name
  vpc_security_group_ids = [aws_security_group.ecs_instances.id]
  user_data              = base64encode(templatefile("${path.module}/set_name_cl.sh", { cluster_name = aws_ecs_cluster.main_cluster.name }))

  iam_instance_profile {
    arn = aws_iam_instance_profile.ec2_ecs_role.arn
  }

  # Require IMDSv2
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
}

resource "aws_autoscaling_group" "ecs_main" {
  name                = "ecs_autoscaling_group"
  min_size            = var.min
  max_size            = var.max
  desired_capacity    = var.dsr
  vpc_zone_identifier = [aws_subnet.public_subnet_1.id, aws_subnet.public_subnet_2.id]

  launch_template {
    id      = aws_launch_template.ecs_main.id
    version = aws_launch_template.ecs_main.latest_version
  }

  tag {
    key                 = "Name"
    value               = "ecs-instance"
    propagate_at_launch = true
  }
}

resource "aws_ecs_service" "main_cluster_services" {
  name            = "ecs-services"
  cluster         = aws_ecs_cluster.main_cluster.id
  task_definition = aws_ecs_task_definition.service.arn
  desired_count   = var.desired_count_services

  load_balancer {
    target_group_arn = aws_lb_target_group.ecs_main.arn
    container_name   = var.ServiceName
    container_port   = var.PortNumber
  }

  depends_on = [aws_lb_listener.ecs_main]
}

resource "aws_ecs_task_definition" "service" {
  family = "service"
  container_definitions = templatefile("${path.module}/service.json", {
    name          = var.ServiceName
    image         = var.ImageName
    memory        = var.ContainerMemory
    containerPort = var.PortNumber
  })
}

output "load_balancer_ip" {
  description = "DNS name of the application"
  value       = aws_lb.ecs_main.dns_name
}
