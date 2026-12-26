terraform {
  required_version = ">= 1.5"
}

variable "eks_cluster_name" {
  type    = string
  default = "kitchensink-cluster"
}

variable "argocd_domain" {
  type    = string
  default = "argocd.kitchensink.example.io"
}

variable "argocd_server_replicas" {
  type    = number
  default = 2
}

variable "argocd_server_pdb_enabled" {
  type    = bool
  default = true
}

variable "argocd_server_min_pdb" {
  type    = number
  default = 1
}

variable "enable_argocd_notifications" {
  type    = bool
  default = true
}

variable "enable_ui_exec" {
  type    = bool
  default = true
}

variable "argocd_image_tag" {
  type    = string
  default = "v3.3.19"
}

variable "crossplane_enabled" {
  type    = bool
  default = true
}

variable "argocd_role_arn" {
  type    = string
  default = ""
}

variable "irsa_case_role_arn" {
  type    = string
  default = "arn:aws:iam::111122223333:role/argocd-controller"
}

variable "aws_region" {
  type    = string
  default = "eu-west-1"
}

variable "remote_clusters" {
  type = map(object({
    endpoint     = string
    ca_data      = string
    cluster_name = string
    environment  = string
    labels       = optional(map(string), {})
    annotations  = optional(map(string), {})
  }))
  default = {
    dev = {
      endpoint     = "https://ABCDEF.gr7.eu-west-1.eks.amazonaws.com"
      ca_data      = "Q0EtREFUQQ=="
      cluster_name = "example-dev"
      environment  = "dev"
      labels       = { enable_example = "true" }
      annotations  = { "example.io/owner" = "platform" }
    }
  }
}

variable "ingress_configurations" {
  type = object({
    enabled     = optional(bool, false)
    class       = optional(string, "nginx")
    tls         = optional(bool, false)
    annotations = optional(map(string), {})
    controller  = optional(string, "generic")
  })
  default = {
    enabled    = true
    class      = "alb"
    tls        = true
    controller = "aws"
    annotations = {
      "alb.ingress.kubernetes.io/scheme"      = "internet-facing"
      "alb.ingress.kubernetes.io/target-type" = "ip"
    }
  }
}

variable "argocd_users" {
  type = map(object({
    role = string
  }))
  default = {
    alice = { role = "developer" }
    bob   = { role = "admin" }
  }
}

variable "projects" {
  type = list(object({
    project_name          = string
    project_description   = string
    destination_namespace = optional(string, "*")
    destination_server    = optional(string, "https://kubernetes.default.svc")
    developer_access      = optional(bool, true)
  }))
  default = [
    {
      project_name        = "team-payments"
      project_description = "Payments team deployment project"
    }
  ]
}

variable "admin_only_case_projects" {
  type = list(object({
    project_name          = string
    project_description   = string
    destination_namespace = optional(string, "*")
    destination_server    = optional(string, "https://kubernetes.default.svc")
    developer_access      = optional(bool, true)
  }))
  default = [
    {
      project_name        = "team-payments"
      project_description = "Payments team deployment project"
    },
    {
      project_name        = "team-addons"
      project_description = "Admin-only add-ons project"
      developer_access    = false
    }
  ]
}

variable "argocd_root_applications" {
  type = list(any)
  default = [
    {
      app_name       = "bootstrap-addons"
      repository_url = "https://github.com/example-org/argocd-apps.git"
      repo_path      = "bootstrap/addons"
      branch         = "main"
    },
    {
      app_name       = "platform-apps"
      repository_url = "https://github.com/example-org/argocd-apps.git"
      repo_path      = "platform"
      branch         = "main"
    },
    {
      app_name        = "bootstrap-root"
      repository_url  = "https://github.com/example-org/argocd-apps.git"
      repo_path       = "bootstrap"
      branch          = "main"
      in_cluster_only = true
      automated       = false
      finalizer       = false
    }
  ]
}

locals {
  dev_users = [
    for key, user in var.argocd_users : key if user.role == "developer"
  ]

  admin_users = [
    for key, user in var.argocd_users : key if user.role == "admin"
  ]

  main_project = [
    {
      project_name          = var.eks_cluster_name
      project_description   = "${var.eks_cluster_name} Deployment Project"
      destination_namespace = "*"
      destination_server    = "https://kubernetes.default.svc"
    }
  ]

  projects = concat(local.main_project, var.projects)

  eks_helm_map = {
    argocd_ingress_enabled      = var.ingress_configurations.enabled
    ingress_class_name          = var.ingress_configurations.class
    ingress_tls_enabled         = var.ingress_configurations.tls
    ingress_annotations         = var.ingress_configurations.annotations
    ingress_controller          = var.ingress_configurations.controller
    argocd_domain               = var.argocd_domain
    enable_argocd_notifications = var.enable_argocd_notifications
    argocd_server_replicas      = var.argocd_server_replicas
    argocd_server_pdb_enabled   = var.argocd_server_pdb_enabled
    argocd_server_min_pdb       = var.argocd_server_min_pdb
    projects                    = local.projects
    developer_projects          = [for p in var.projects : p if p.developer_access]
    enable_ui_exec              = var.enable_ui_exec
    devusers                    = local.dev_users
    admin_users                 = local.admin_users
    crossplane_enabled          = var.crossplane_enabled
    argocd_image_tag            = var.argocd_image_tag
    argocd_role_arn             = var.argocd_role_arn
  }

  remote_cluster_secrets = {
    for key, c in var.remote_clusters : "${key}-cluster-secret" => {
      labels = merge(c.labels, {
        "argocd.argoproj.io/secret-type" = "cluster"
        clustername                      = c.cluster_name
        environment                      = c.environment
        region                           = var.aws_region
      })
      annotations = c.annotations
      data = {
        name   = c.cluster_name
        server = c.endpoint
        config = jsonencode({
          awsAuthConfig   = { clusterName = c.cluster_name }
          tlsClientConfig = { insecure = false, caData = c.ca_data }
        })
      }
    }
  }
}

output "argocd_values" {
  description = "Rendered base-config.yaml (argo-cd chart values) for the kitchen-sink input set"
  value       = templatefile("${path.module}/../../files/base-config.yaml", local.eks_helm_map)
}

output "argocd_apps_values" {
  description = "Rendered argocd-apps.yaml.tmpl (argocd-apps chart values) for the kitchen-sink input set"
  value = templatefile("${path.module}/../../files/argocd-apps.yaml.tmpl", {
    applications     = var.argocd_root_applications
    projects         = local.projects
    eks_cluster_name = var.eks_cluster_name
  })
}

output "argocd_values_irsa" {
  description = "base-config.yaml rendered with argocd_role_arn set (IRSA case)"
  value = templatefile("${path.module}/../../files/base-config.yaml",
  merge(local.eks_helm_map, { argocd_role_arn = var.irsa_case_role_arn }))
}

output "argocd_values_admin_only_project" {
  description = "base-config.yaml with one developer_access = false project: no role:developers policy lines for it"
  value = templatefile("${path.module}/../../files/base-config.yaml", merge(local.eks_helm_map, {
    projects           = concat(local.main_project, var.admin_only_case_projects)
    developer_projects = [for p in var.admin_only_case_projects : p if p.developer_access]
  }))
}

output "argocd_apps_values_admin_only_project" {
  description = "argocd-apps.yaml.tmpl with one developer_access = false project: its AppProject is rendered"
  value = templatefile("${path.module}/../../files/argocd-apps.yaml.tmpl", {
    applications     = var.argocd_root_applications
    projects         = concat(local.main_project, var.admin_only_case_projects)
    eks_cluster_name = var.eks_cluster_name
  })
}

output "remote_cluster_secrets" {
  description = "Cluster Secret shape rendered by kubernetes_secret_v1.remote_cluster for the example remote_clusters"
  value       = yamlencode(local.remote_cluster_secrets)
}
