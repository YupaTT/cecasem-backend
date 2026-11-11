# Módulo reutilizable: un contenedor Docker. Recibe variables y devuelve outputs.
terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

variable "nombre" {
  type = string
}

variable "imagen" {
  type = string
}

variable "puerto_externo" {
  type = number
}

variable "puerto_interno" {
  type    = number
  default = 80
}

resource "docker_image" "this" {
  name         = var.imagen
  keep_locally = true
}

resource "docker_container" "this" {
  name  = var.nombre
  image = docker_image.this.image_id
  ports {
    internal = var.puerto_interno
    external = var.puerto_externo
  }
}

output "url" {
  value = "http://localhost:${var.puerto_externo}"
}
