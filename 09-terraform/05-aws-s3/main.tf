# Bucket S3 "bien hecho": privado, cifrado, con versionado y regla de ciclo de vida.
# Es el ejemplo de AWS que más sale en pruebas técnicas.
terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

# Credenciales: NUNCA en el código. Las toma de `aws configure`, de AWS_PROFILE
# o de AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY.
provider "aws" {
  region = var.region

  default_tags { # Se agregan a TODOS los recursos que lo soportan
    tags = {
      Proyecto  = "kubernetes-labs"
      ManagedBy = "terraform"
    }
  }
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "prefijo" {
  type    = string
  default = "lab-examen"
}

# Los nombres de bucket son únicos en TODO AWS → sufijo aleatorio
resource "random_id" "sufijo" {
  byte_length = 4
}

resource "aws_s3_bucket" "this" {
  bucket        = "${var.prefijo}-${random_id.sufijo.hex}"
  force_destroy = true # Permite destroy aunque tenga archivos (solo en labs; en prod: false)
}

# Desde el provider v4, cada configuración del bucket es un recurso aparte

resource "aws_s3_bucket_public_access_block" "this" { # Bloquea cualquier acceso público
  bucket                  = aws_s3_bucket.this.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "this" { # Guarda versiones anteriores de cada objeto
  bucket = aws_s3_bucket.this.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" { # Cifrado en reposo
  bucket = aws_s3_bucket.this.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # o "aws:kms" con kms_master_key_id
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "this" { # Ahorro: mover/borrar objetos viejos
  bucket = aws_s3_bucket.this.id
  rule {
    id     = "logs"
    status = "Enabled"
    filter {
      prefix = "logs/"
    }
    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }
    expiration {
      days = 90
    }
    noncurrent_version_expiration { # Borra versiones viejas a los 30 días
      noncurrent_days = 30
    }
  }
}

# Subir un archivo al bucket
resource "aws_s3_object" "hola" {
  bucket       = aws_s3_bucket.this.id
  key          = "hola.txt"
  content      = "Hola desde Terraform\n"
  content_type = "text/plain"
}

output "bucket" {
  value = aws_s3_bucket.this.bucket
}

output "arn" {
  value = aws_s3_bucket.this.arn
}

output "probar" {
  value = "aws s3 ls s3://${aws_s3_bucket.this.bucket}/"
}
