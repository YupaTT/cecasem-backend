# Red típica de AWS: VPC con subredes públicas y privadas en 2 zonas.
#
#   VPC 10.0.0.0/16
#   ├── pública  10.0.0.0/24 (zona a) ─┐
#   ├── pública  10.0.1.0/24 (zona b) ─┴─ route table → Internet Gateway → internet
#   ├── privada  10.0.10.0/24 (zona a) ─┐
#   └── privada  10.0.11.0/24 (zona b) ─┴─ route table (sin salida; con NAT Gateway sí la tendría)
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

variable "nombre" {
  type    = string
  default = "lab"
}

variable "cidr" {
  type    = string
  default = "10.0.0.0/16"
}

# Data source: las zonas de disponibilidad de la región (no se crean, se leen)
data "aws_availability_zones" "disponibles" {
  state = "available"
}

locals {
  zonas = slice(data.aws_availability_zones.disponibles.names, 0, 2) # Las 2 primeras
}

resource "aws_vpc" "this" {
  cidr_block           = var.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true # Las instancias reciben nombre DNS
  tags                 = { Name = "${var.nombre}-vpc" }
}

resource "aws_internet_gateway" "this" { # La puerta de la VPC hacia internet
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.nombre}-igw" }
}

resource "aws_subnet" "publica" {
  count                   = length(local.zonas)
  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.cidr, 8, count.index) # 10.0.0.0/24, 10.0.1.0/24
  availability_zone       = local.zonas[count.index]
  map_public_ip_on_launch = true # Lo que la hace "pública" (junto con la ruta al IGW)
  tags                    = { Name = "${var.nombre}-publica-${count.index}" }
}

resource "aws_subnet" "privada" {
  count             = length(local.zonas)
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.cidr, 8, count.index + 10) # 10.0.10.0/24, 10.0.11.0/24
  availability_zone = local.zonas[count.index]
  tags              = { Name = "${var.nombre}-privada-${count.index}" }
}

resource "aws_route_table" "publica" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block = "0.0.0.0/0"                  # Todo lo que no sea de la VPC...
    gateway_id = aws_internet_gateway.this.id # ...sale por el Internet Gateway
  }
  tags = { Name = "${var.nombre}-rt-publica" }
}

resource "aws_route_table_association" "publica" {
  count          = length(aws_subnet.publica)
  subnet_id      = aws_subnet.publica[count.index].id
  route_table_id = aws_route_table.publica.id
}

# Nota: sin NAT Gateway (cuesta ~32 USD/mes). Para que las privadas salgan a internet:
#   aws_eip + aws_nat_gateway en una subred pública + ruta 0.0.0.0/0 → nat_gateway_id en esta tabla.
resource "aws_route_table" "privada" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.nombre}-rt-privada" }
}

resource "aws_route_table_association" "privada" {
  count          = length(aws_subnet.privada)
  subnet_id      = aws_subnet.privada[count.index].id
  route_table_id = aws_route_table.privada.id
}

output "vpc_id" {
  value = aws_vpc.this.id
}

output "subredes_publicas" {
  value = aws_subnet.publica[*].id
}

output "subredes_privadas" {
  value = aws_subnet.privada[*].id
}
