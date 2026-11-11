# Outputs: lo que Terraform muestra al final del apply (y lo que lee otro módulo)

output "prefijo" {
  value = local.prefijo
}

output "archivos_numerados" {
  value = local_file.numerado[*].filename # splat: la lista de todos los filename
}

output "servicios" {
  value = { for k, f in local_file.servicio : k => f.filename }
}

output "contenido_leido" {
  value = data.local_file.leido.content
}

output "api_key" {
  value     = var.api_key
  sensitive = true # Se ve con: terraform output -raw api_key
}
