# Infra para guardar el state de Terraform en S3 con lock en DynamoDB.
# Pregunta clásica: "¿dónde guardas el state en un equipo?".
#
# Paso 1: terraform init && terraform apply   (crea el bucket y la tabla, state local)
# Paso 2: en OTRO proyecto, usa el bloque backend del output "backend_config" y corre terraform init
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

data "aws_caller_identity" "actual" {} # ID de la cuenta AWS con la que estás logueado

locals {
  bucket = "tfstate-${data.aws_caller_identity.actual.account_id}-${var.region}" # Único por cuenta y región
}

resource "aws_s3_bucket" "state" {
  bucket = local.bucket

  lifecycle {
    prevent_destroy = true # terraform destroy falla: perder el state es perder el control de la infra
  }
}

resource "aws_s3_bucket_versioning" "state" { # Si un apply corrompe el state, recuperas la versión anterior
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" { # El state puede tener secretos
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_dynamodb_table" "lock" { # Evita que dos personas hagan apply a la vez
  name         = "tf-locks"
  billing_mode = "PAY_PER_REQUEST" # Sin capacidad fija: casi gratis
  hash_key     = "LockID"          # Terraform exige exactamente este nombre

  attribute {
    name = "LockID"
    type = "S"
  }
}

output "backend_config" {
  value = <<-EOT
    terraform {
      backend "s3" {
        bucket         = "${aws_s3_bucket.state.bucket}"
        key            = "mi-proyecto/terraform.tfstate"
        region         = "${var.region}"
        dynamodb_table = "${aws_dynamodb_table.lock.name}"
        encrypt        = true
      }
    }
  EOT
}
