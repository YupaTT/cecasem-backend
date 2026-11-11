# Variables de entrada: se pasan con -var, un archivo .tfvars o variables de entorno TF_VAR_<nombre>

variable "proyecto" {
  description = "Nombre del proyecto, se usa como prefijo"
  type        = string
  default     = "lab"
}

variable "entorno" {
  description = "dev, test o prod"
  type        = string
  default     = "dev"

  validation { # Falla en el plan si el valor no es válido
    condition     = contains(["dev", "test", "prod"], var.entorno)
    error_message = "entorno debe ser dev, test o prod."
  }
}

variable "cantidad" {
  description = "Cuántos archivos crear con count"
  type        = number
  default     = 2
}

variable "servicios" {
  description = "Mapa servicio => puerto, para for_each"
  type        = map(number)
  default = {
    web = 80
    api = 3000
  }
}

variable "api_key" {
  description = "Ejemplo de valor sensible"
  type        = string
  default     = "clave-de-prueba"
  sensitive   = true # No se muestra en plan/apply ni en outputs
}
