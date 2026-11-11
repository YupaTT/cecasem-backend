# Levanta un contenedor Nginx con Docker. Solo necesita Docker corriendo.
terraform {
  required_version = ">= 1.5"
  required_providers {
    docker = {
      source  = "kreuzwerker/docker" # Provider de la comunidad (no es de hashicorp/)
      version = "~> 3.0"
    }
  }
}

provider "docker" {} # Usa el socket local: unix:///var/run/docker.sock

variable "puerto" {
  type    = number
  default = 8080
}

# Descarga la imagen (como docker pull)
resource "docker_image" "nginx" {
  name         = "nginx:1.30-alpine"
  keep_locally = true # En destroy no borra la imagen
}

# Crea el contenedor (como docker run -d -p 8080:80)
resource "docker_container" "web" {
  name  = "tf-nginx"
  image = docker_image.nginx.image_id # Referencia a otro recurso → Terraform crea la imagen primero

  ports {
    internal = 80
    external = var.puerto
  }

  env = ["ENTORNO=dev"]

  restart = "unless-stopped"
}

output "url" {
  value = "http://localhost:${var.puerto}"
}
