# Servidor web en EC2: AMI buscada con data source, Security Group, user_data que instala Nginx
# y un rol IAM para entrar por SSM (sin abrir el puerto 22 ni usar llaves SSH).
# Usa la VPC por defecto de la cuenta para no depender de 06-aws-vpc.
terraform {
  required_version = ">= 1.5"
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

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "tipo_instancia" {
  type    = string
  default = "t3.micro" # Capa gratuita en la mayoría de regiones
}

variable "mi_ip" {
  description = "Tu IP pública con /32 para limitar el acceso HTTP (curl ifconfig.me)"
  type        = string
  default     = "0.0.0.0/0" # Abierto a todos: solo para el lab
}

# --- Data sources: leer lo que ya existe en la cuenta ---

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# Última AMI de Amazon Linux 2023 (en vez de escribir un ami-xxxx que cambia por región)
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# --- Security Group: el firewall de la instancia ---

resource "aws_security_group" "web" {
  name        = "lab-web-sg"
  description = "HTTP de entrada, todo de salida"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.mi_ip]
  }

  egress { # Salida libre (para instalar paquetes)
    from_port   = 0
    to_port     = 0
    protocol    = "-1" # todos los protocolos
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# --- IAM: rol que asume la instancia para usar SSM Session Manager ---

resource "aws_iam_role" "ec2" {
  name = "lab-ec2-ssm"
  assume_role_policy = jsonencode({ # Quién puede asumir el rol: el servicio EC2
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" { # Qué puede hacer: política administrada de AWS
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2" { # El "envoltorio" que conecta el rol con la instancia
  name = "lab-ec2-ssm"
  role = aws_iam_role.ec2.name
}

# --- La instancia ---

resource "aws_instance" "web" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.tipo_instancia
  subnet_id              = data.aws_subnets.default.ids[0]
  vpc_security_group_ids = [aws_security_group.web.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2.name

  # Script que corre una sola vez en el primer arranque
  user_data = <<-EOT
    #!/bin/bash
    dnf install -y nginx
    echo "<h1>Hola desde $(hostname) con Terraform</h1>" > /usr/share/nginx/html/index.html
    systemctl enable --now nginx
  EOT

  user_data_replace_on_change = true # Si cambias el script, recrea la instancia

  metadata_options {
    http_tokens = "required" # IMDSv2 obligatorio (buena práctica de seguridad)
  }

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "lab-web" }
}

output "url" {
  value = "http://${aws_instance.web.public_ip}" # Tarda ~1 minuto en responder
}

output "conectarse" {
  value = "aws ssm start-session --target ${aws_instance.web.id}"
}
