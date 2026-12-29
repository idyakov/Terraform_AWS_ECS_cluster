resource "aws_iam_role" "ec2_ecs_role" {
  name = "ec2_ecs_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
    ]
  })
}

# AWS managed policy with the permissions the ECS agent needs
resource "aws_iam_role_policy_attachment" "ecs_agent" {
  role       = aws_iam_role.ec2_ecs_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEC2ContainerServiceforEC2Role"
}

resource "aws_iam_instance_profile" "ec2_ecs_role" {
  name = "ec2_ecs_role"
  role = aws_iam_role.ec2_ecs_role.name
}
