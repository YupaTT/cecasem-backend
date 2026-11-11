# Lo mismo que kubectl apply, pero con Terraform: Namespace + ConfigMap + Deployment + Service.
# Usa el kubeconfig local (el clúster kind de los labs).
terraform {
  required_version = ">= 1.5"
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.30"
    }
  }
}

variable "contexto" {
  description = "Contexto de ~/.kube/config (kubectl config get-contexts)"
  type        = string
  default     = "kind-k8s-lab"
}

variable "replicas" {
  type    = number
  default = 2
}

provider "kubernetes" {
  config_path    = "~/.kube/config"
  config_context = var.contexto
}

locals {
  labels = { app = "web-tf" }
}

resource "kubernetes_namespace_v1" "ns" {
  metadata {
    name = "terraform-lab"
  }
}

resource "kubernetes_config_map_v1" "env" {
  metadata {
    name      = "web-env"
    namespace = kubernetes_namespace_v1.ns.metadata[0].name # Referencia → se crea después del namespace
  }
  data = {
    ENTORNO   = "dev"
    LOG_LEVEL = "info"
  }
}

resource "kubernetes_deployment_v1" "web" {
  metadata {
    name      = "web"
    namespace = kubernetes_namespace_v1.ns.metadata[0].name
    labels    = local.labels
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = local.labels
    }

    template {
      metadata {
        labels = local.labels
      }
      spec {
        container {
          name  = "nginx"
          image = "nginx:1.30-alpine"

          port {
            container_port = 80
          }

          env_from {
            config_map_ref {
              name = kubernetes_config_map_v1.env.metadata[0].name
            }
          }

          resources {
            requests = { cpu = "50m", memory = "32Mi" }
            limits   = { memory = "64Mi" }
          }

          readiness_probe {
            http_get {
              path = "/"
              port = 80
            }
            period_seconds = 5
          }
        }
      }
    }
  }
}

resource "kubernetes_service_v1" "web" {
  metadata {
    name      = "web"
    namespace = kubernetes_namespace_v1.ns.metadata[0].name
  }
  spec {
    selector = local.labels
    type     = "ClusterIP"
    port {
      port        = 80
      target_port = 80
    }
  }
}

output "probar" {
  value = "kubectl port-forward -n ${kubernetes_namespace_v1.ns.metadata[0].name} svc/web 8081:80"
}
