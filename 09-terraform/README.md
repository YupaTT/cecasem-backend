# 09 · Terraform

Ejemplos pequeños de Terraform, de lo más básico a módulos, con lo que más se ve en pruebas técnicas. Cada carpeta es independiente: entras, `terraform init`, `terraform apply`.

| Carpeta | Qué necesita | Qué enseña |
|---|---|---|
| [`01-basico/`](01-basico/) | Nada (crea archivos locales) | Estructura de archivos, variables con validación, `locals`, `count`, `for_each`, condicionales, expresiones `for`, `sensitive`, data sources, outputs |
| [`02-docker/`](02-docker/) | Docker | Provider de la comunidad, referencias entre recursos, levantar un Nginx |
| [`03-kubernetes/`](03-kubernetes/) | Un clúster (el `k8s-lab` de kind) | Namespace + ConfigMap + Deployment + Service: lo mismo que el lab 08, pero con Terraform |
| [`04-modulo/`](04-modulo/) | Docker | Crear un módulo y usarlo varias veces con `for_each` |
| [`05-aws-s3/`](05-aws-s3/) | Cuenta AWS | Bucket S3 privado, cifrado, con versionado, ciclo de vida y un objeto subido |
| [`06-aws-vpc/`](06-aws-vpc/) | Cuenta AWS | VPC con subredes públicas y privadas en 2 zonas, Internet Gateway, route tables, `cidrsubnet` |
| [`07-aws-ec2/`](07-aws-ec2/) | Cuenta AWS | EC2 con Nginx por `user_data`, Security Group, AMI con data source, rol IAM para SSM |
| [`08-aws-backend-remoto/`](08-aws-backend-remoto/) | Cuenta AWS | Bucket S3 + tabla DynamoDB para guardar el state en equipo, `prevent_destroy` |

## Instalar Terraform

```bash
# Linux (binario oficial): https://developer.hashicorp.com/terraform/install
terraform version

# Sin instalar nada, con Docker (desde la carpeta del ejemplo):
docker run --rm -it -v $PWD:/w -w /w hashicorp/terraform:1.9.8 init
```

## Correr los ejemplos

```bash
cd 09-terraform/01-basico
terraform init                      # descarga providers → carpeta .terraform/
terraform plan                      # qué va a hacer (no cambia nada)
terraform apply                     # lo hace (pide "yes")
terraform output                    # ver los outputs otra vez
terraform apply -var entorno=prod   # cambia una variable: aparece PRODUCCION.txt
cp terraform.tfvars.example terraform.tfvars && terraform apply   # variables desde archivo
terraform destroy                   # borra todo lo que creó
```

```bash
cd ../02-docker && terraform init && terraform apply
curl localhost:8080
terraform destroy
```

```bash
make cluster                        # desde la raíz del repo, si no existe el clúster
cd 09-terraform/03-kubernetes && terraform init && terraform apply
kubectl get all -n terraform-lab
terraform destroy
# Otro contexto: terraform apply -var contexto=$(kubectl config current-context)
```

```bash
cd ../04-modulo && terraform init && terraform apply
curl localhost:8091 ; curl localhost:8092
terraform destroy
```

## Ejemplos de AWS (05 a 08)

**Credenciales: nunca en el código.** El provider las toma solo de:

```bash
aws configure                       # guarda las llaves en ~/.aws/credentials
export AWS_PROFILE=mi-perfil        # o un perfil concreto
# o: export AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=... AWS_REGION=us-east-1
aws sts get-caller-identity         # comprobar con qué cuenta estás
```

```bash
cd 09-terraform/05-aws-s3
terraform init && terraform apply
aws s3 ls s3://$(terraform output -raw bucket)/
terraform destroy
```

Costo: S3, VPC, IAM y DynamoDB on-demand son prácticamente gratis en un lab. La EC2 `t3.micro` entra en la capa gratuita, pero **corre `terraform destroy` al terminar**. El `06-aws-vpc` no crea NAT Gateway a propósito, porque cuesta unos 32 USD al mes.

El `08-aws-backend-remoto` tiene `prevent_destroy`: para borrarlo, quita ese bloque, vacía el bucket y luego `terraform destroy`.

**Sin cuenta de AWS**: [LocalStack](https://github.com/localstack/localstack) emula S3, DynamoDB, IAM y EC2 (básico) en Docker:

```bash
docker run -d -p 4566:4566 localstack/localstack
pip install terraform-local         # trae el comando tflocal, que apunta los providers a LocalStack
cd 09-terraform/05-aws-s3 && tflocal init && tflocal apply
```

### Lo que preguntan de AWS + Terraform

| Pregunta | Respuesta corta |
|---|---|
| ¿Por qué el bucket tiene un sufijo aleatorio? | Los nombres de S3 son únicos en todo AWS, no solo en tu cuenta |
| ¿Por qué tantos recursos `aws_s3_bucket_*`? | Desde el provider v4, versionado, cifrado, acceso público y ciclo de vida son recursos separados del bucket |
| ¿Qué hace pública a una subred? | Una ruta `0.0.0.0/0` hacia un Internet Gateway (y `map_public_ip_on_launch`) |
| ¿Cómo salen a internet las subredes privadas? | Por un NAT Gateway ubicado en una subred pública |
| ¿Security Group vs NACL? | SG: por instancia, con estado (la respuesta sale sola), solo reglas *allow*. NACL: por subred, sin estado, *allow* y *deny* |
| ¿Cómo das permisos a una EC2? | Con un rol IAM + instance profile, nunca con llaves dentro de la instancia |
| ¿Cómo entras sin abrir el 22? | SSM Session Manager (`aws ssm start-session`) |
| ¿Por qué buscar la AMI con `data "aws_ami"`? | Los ID de AMI cambian por región y con cada actualización |
| ¿Qué es `user_data`? | Un script que corre una vez en el primer arranque |
| ¿Cómo pones tags en todo? | `default_tags` en el bloque `provider "aws"` |

---

# Chuleta para la prueba técnica

## El flujo

```
escribir .tf → init → fmt → validate → plan → apply → (cambiar) → plan → apply → destroy
```

| Comando | Para qué |
|---|---|
| `terraform init` | Descarga providers y módulos, configura el backend. Primero siempre, y cada vez que agregas un provider o módulo |
| `terraform fmt -recursive` | Formatea el código |
| `terraform validate` | Revisa sintaxis y tipos (sin conectarse a nada) |
| `terraform plan` | Muestra qué va a crear (`+`), cambiar (`~`), destruir (`-`) o recrear (`-/+`) |
| `terraform plan -out=plan.tfplan` + `terraform apply plan.tfplan` | Aplica exactamente lo que revisaste (así se hace en CI/CD) |
| `terraform apply -auto-approve` | Sin preguntar (solo en CI o en labs) |
| `terraform apply -target=local_file.hola` | Solo un recurso (para emergencias, no como costumbre) |
| `terraform apply -replace=docker_container.web` | Forzar que se recree un recurso |
| `terraform destroy` | Borra todo lo del estado |
| `terraform output -raw api_key` | Ver un output (incluso uno `sensitive`) |
| `terraform console` | Probar expresiones: `> upper("hola")`, `> var.servicios` |
| `terraform providers` / `terraform version` | Qué providers y versiones usa |

## El estado (state)

`terraform.tfstate` es la "memoria" de Terraform: qué recursos creó y con qué IDs. Sin él, Terraform no sabe que algo ya existe.

| Comando | Para qué |
|---|---|
| `terraform state list` | Qué recursos maneja |
| `terraform state show local_file.hola` | Detalle de uno |
| `terraform state mv a b` | Renombrar en el estado sin recrear (o usa un bloque `moved {}`) |
| `terraform state rm a` | Que Terraform lo "olvide" sin borrarlo de verdad |
| `terraform import docker_container.web <id>` | Traer al estado algo creado a mano (o un bloque `import {}`, desde la 1.5) |
| `terraform refresh` / `plan -refresh-only` | Comparar el estado con la realidad (detectar *drift*) |

Reglas que siempre preguntan:
- **El state no se sube a Git**: puede tener contraseñas en texto plano. Ver el `.gitignore`.
- **En equipo se usa un backend remoto** (S3 + DynamoDB para el lock, GCS, Azure Blob, Terraform Cloud, GitLab), para que todos usen el mismo estado y no apliquen a la vez:

```hcl
terraform {
  backend "s3" {
    bucket         = "mi-empresa-tfstate"
    key            = "prod/red/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "tf-locks" # lock: evita dos apply al mismo tiempo
    encrypt        = true
  }
}
```

- `.terraform.lock.hcl` **sí** se sube: fija las versiones exactas de los providers.

## Bloques del lenguaje (HCL)

| Bloque | Qué es | Ejemplo en |
|---|---|---|
| `terraform {}` | Versión de Terraform, providers requeridos, backend | `01-basico/versions.tf` |
| `provider "x" {}` | Configura cómo conectarse (credenciales, región, kubeconfig) | `03-kubernetes` |
| `resource "tipo" "nombre" {}` | Algo que Terraform crea y administra | todos |
| `data "tipo" "nombre" {}` | Algo que solo lee (ya existe) | `01-basico/main.tf` |
| `variable "x" {}` | Entrada → `var.x` | `01-basico/variables.tf` |
| `locals {}` | Valores calculados → `local.x` | `01-basico/main.tf` |
| `output "x" {}` | Salida | `01-basico/outputs.tf` |
| `module "x" {}` | Reutilizar otra carpeta de Terraform | `04-modulo` |

Prioridad de las variables (la última gana): `default` → `TF_VAR_x` → `terraform.tfvars` → `*.auto.tfvars` → `-var-file` / `-var`.

## Meta-argumentos

```hcl
count      = 3                         # copias → recurso[0], recurso[1]...
for_each   = var.mapa                  # una por clave → recurso["web"]; each.key / each.value
depends_on = [recurso.otro]            # orden explícito cuando Terraform no lo puede deducir
provider   = aws.otra_region           # usar un provider con alias

lifecycle {
  create_before_destroy = true         # crea el nuevo antes de borrar el viejo (sin corte)
  prevent_destroy       = true         # destroy falla: protege bases de datos, buckets...
  ignore_changes        = [tags]       # no revertir cambios hechos fuera de Terraform
}
```

**`count` vs `for_each`**: con `count`, si borras el elemento del medio de una lista, todos los siguientes se renumeran y se **recrean**. Con `for_each` cada recurso tiene su clave fija. Usa `count` solo para "0 o 1" (crear o no) o para copias idénticas.

## Funciones que más salen

```hcl
"${var.a}-${var.b}"                    # interpolación
var.entorno == "prod" ? 3 : 1          # condicional
[for s in var.lista : upper(s)]        # for → lista
{ for k, v in var.mapa : k => v * 2 }  # for → mapa
recurso.x[*].id                        # splat: todos los id
lookup(var.mapa, "clave", "default")
merge(local.tags, { extra = "si" })
length(var.lista)   join(",", var.lista)   split(",", "a,b")
file("script.sh")   templatefile("tpl.tftpl", { nombre = "x" })
jsonencode({...})   yamlencode({...})   base64encode("x")
cidrsubnet("10.0.0.0/16", 8, 1)        # → 10.0.1.0/24 (redes en AWS/GCP)
```

## Workspaces (varios entornos con el mismo código)

```bash
terraform workspace new dev
terraform workspace new prod
terraform workspace select dev
terraform workspace list
# en el código: terraform.workspace  → "dev" / "prod"
```

En proyectos grandes es más común una carpeta por entorno (`envs/dev`, `envs/prod`) que llama a los mismos módulos.

## Preguntas típicas de entrevista

| Pregunta | Respuesta corta |
|---|---|
| ¿Terraform vs Ansible? | Terraform crea infraestructura (declarativo, con estado). Ansible configura lo que ya existe (instala paquetes, archivos). Se usan juntos |
| ¿Qué es el state y dónde lo guardas? | El mapeo código ↔ recursos reales. En un backend remoto con lock y cifrado, nunca en Git |
| ¿Qué pasa si alguien cambia algo a mano? | *Drift*: el próximo `plan` lo muestra y `apply` lo revierte (o usas `ignore_changes`) |
| ¿Cómo manejas secretos? | Variables `sensitive`, valores desde Vault / Secrets Manager / variables de CI, nunca en `.tf` ni `.tfvars` subidos |
| ¿Cómo reutilizas código? | Módulos, versionados (tag de git o Registry) |
| ¿Cómo evitas dos `apply` a la vez? | State locking del backend (DynamoDB, GCS, Terraform Cloud) |
| ¿Qué hace `init`? | Descarga providers/módulos y configura el backend |
| ¿Cómo traes un recurso existente? | `terraform import` o un bloque `import {}` |
| ¿Cómo lo corres en CI/CD? | `fmt -check` → `validate` → `plan -out` (revisión en el MR) → `apply plan` en la rama main |
| ¿OpenTofu? | Fork open source de Terraform (tras el cambio de licencia de HashiCorp), comando `tofu`, mismo lenguaje |

## Errores comunes

| Error | Causa |
|---|---|
| `Error: Inconsistent dependency lock file` / `provider not installed` | Falta `terraform init` (o `init -upgrade` tras cambiar versiones) |
| `Error acquiring the state lock` | Otro apply en curso, o uno se cortó: `terraform force-unlock <ID>` (con cuidado) |
| `Reference to undeclared resource` | Nombre mal escrito: es `tipo.nombre`, no solo `nombre` |
| `Invalid for_each argument` | `for_each` necesita un mapa o un set conocido en el plan (usa `toset(lista)`) |
| `already exists` | El recurso existe pero no está en el estado → `terraform import` |
