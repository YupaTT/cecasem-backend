# locals: valores calculados que se reutilizan (como constantes)
locals {
  prefijo = "${var.proyecto}-${var.entorno}"
  etiquetas = {
    proyecto = var.proyecto
    entorno  = var.entorno
  }
}

# Un recurso simple
resource "local_file" "hola" {
  filename = "${path.module}/salida/hola.txt"
  content  = "Hola desde ${local.prefijo}\n"
}

# count: N copias iguales del recurso → local_file.numerado[0], [1], ...
resource "local_file" "numerado" {
  count    = var.cantidad
  filename = "${path.module}/salida/archivo-${count.index}.txt"
  content  = "Soy el archivo ${count.index}\n"
}

# for_each: una copia por cada elemento de un mapa → local_file.servicio["web"], ["api"]
# Preferido sobre count: si quitas un elemento, no se renumeran ni recrean los demás
resource "local_file" "servicio" {
  for_each = var.servicios
  filename = "${path.module}/salida/${each.key}.conf"
  content  = "servicio=${each.key}\npuerto=${each.value}\n"
}

# Condicional: solo se crea en prod (count = 0 → no existe)
resource "local_file" "solo_prod" {
  count    = var.entorno == "prod" ? 1 : 0
  filename = "${path.module}/salida/PRODUCCION.txt"
  content  = "Cuidado: esto es prod\n"
}

# jsonencode + expresión for: generar un archivo de configuración
resource "local_file" "config" {
  filename = "${path.module}/salida/config.json"
  content = jsonencode({
    nombre    = local.prefijo
    etiquetas = local.etiquetas
    puertos   = [for nombre, puerto in var.servicios : puerto] # expresión for
  })
}

# Archivo sensible: el contenido no aparece en el plan
resource "local_sensitive_file" "secreto" {
  filename = "${path.module}/salida/.secreto"
  content  = var.api_key
}

# Data source: LEE algo que ya existe (no lo crea)
data "local_file" "leido" {
  filename   = local_file.hola.filename
  depends_on = [local_file.hola] # Dependencia explícita (normalmente Terraform la deduce sola)
}
