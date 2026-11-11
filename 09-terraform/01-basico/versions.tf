# Qué versión de Terraform y qué providers necesita este código
terraform {
  required_version = ">= 1.5"

  required_providers {
    local = {
      source  = "hashicorp/local" # Provider que crea archivos en tu máquina: no necesita nube ni credenciales
      version = "~> 2.5"          # ~> 2.5 = cualquier 2.x desde 2.5 (no salta a 3.0)
    }
  }
}
