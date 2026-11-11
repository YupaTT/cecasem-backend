# Usa el mismo módulo varias veces con for_each: una app por elemento del mapa
terraform {
  required_version = ">= 1.5"
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {}

variable "apps" {
  type = map(object({
    imagen = string
    puerto = number
  }))
  default = {
    nginx  = { imagen = "nginx:1.30-alpine", puerto = 8091 }
    apache = { imagen = "httpd:2.4-alpine", puerto = 8092 }
  }
}

module "app" {
  source   = "./modules/contenedor" # Módulo local (también puede ser un repo git o el Terraform Registry)
  for_each = var.apps

  nombre         = "tf-${each.key}"
  imagen         = each.value.imagen
  puerto_externo = each.value.puerto
}

output "urls" {
  value = { for k, m in module.app : k => m.url } # Outputs del módulo: module.<nombre>[<clave>].<output>
}
