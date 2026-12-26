variable "k8s_namespace" {
  default     = "argocd"
  description = "Namespace to Deploy Argocd"
  type        = string
}

variable "aws_region" {
  description = "AWS Region to Where ECR Registry Resides"
  type        = string
}

variable "argocd_repos" {
  type = map(object({
    type         = string
    ssh_key      = optional(string, "")
    url          = string
    generate_ssh = optional(bool, false)
    username     = optional(string, "")
    password     = optional(string, "")
  }))

  description = "List of Repository containing githuburl, name and type"
  default     = {}

  validation {
    condition = alltrue([
      for key, value in var.argocd_repos : contains(["git", "ssh"], value.type)
    ])
    error_message = "type can be only be `ssh` or `git`"
  }
}

variable "argocd_clients" {
  description = "List of Argocd Clients containing name and Client Role"
  type        = map(any)
  default     = {}
}

variable "argocd_root_applications" {
  description = "List of Root Applications to Deploy. Each entry takes app_name, repository_url, repo_path, branch and optionally in_cluster_only (default false; true limits the generator to the cluster Secret labelled clustername=eks_cluster_name), automated (default true; false omits automated sync), finalizer (default true; false omits resources-finalizer on the ApplicationSet)"
  type        = list(any)
  default     = []
}

variable "argocd_enabled" {
  description = "Deploy Argocd Helm"
  default     = false
  type        = bool
}

variable "argocd_role_arn" {
  description = "IAM role ARN (IRSA) annotated onto the ArgoCD controller, server and applicationSet ServiceAccounts. Empty leaves them unannotated."
  type        = string
  default     = ""
}

variable "argocd_domain" {
  description = "Argocd Host Domain"
  type        = string
}

variable "argocd_version" {
  default     = "9.5.11"
  description = "Version of Argocd Helm to Use"
  type        = string
}

variable "argocd_image_tag" {
  default     = "v3.3.19"
  description = "Argo CD image tag override; empty uses the chart appVersion"
  type        = string
}


variable "argocd_set_values" {
  default     = []
  description = "Arguement for setting Values in Helm Chart that are not passed in the values files"
  type        = list(any)
}

variable "eks_cluster_name" {
  type        = string
  description = "Name of Kubernetes Cluster. Note. change to Cluster"
}

variable "set_values_argocd_helm" {
  type        = list(any)
  description = "List of Set Command to Pass to Prometheus Helm Install"
  default     = []
}

variable "enable_argocd_notifications" {
  type        = bool
  description = "Enable Argocd Notification"
  default     = false
}

variable "slack_token" {
  type        = string
  description = "Slack Token to Send Notifications"
  default     = ""
  sensitive   = true
}

variable "argocd_server_replicas" {
  type        = number
  description = "number of replicas for argpcd server"
  default     = 1
}

variable "argocd_server_pdb_enabled" {
  type        = bool
  description = "enable pod pdb for rapid scaling environments, ensure replicas is over one to enable pdb"
  default     = false
}

variable "argocd_server_min_pdb" {
  type        = number
  description = "minimum number of allowed available pods when pdb is enabled"
  default     = 1
}

variable "argoapps_version" {
  type        = string
  description = "Version of argocd app helm chart"
  default     = "2.0.2"
}


variable "cluster_annotations" {
  type        = map(any)
  description = "Annotations to add to argocd cluster secret"
  default     = {}
}

variable "remote_clusters" {
  description = "Remote clusters to register with ArgoCD, keyed by name. cluster_name is the real EKS cluster name (ArgoCD signs the EKS token for it) and must be unique across entries. Authenticates via awsAuthConfig (IRSA); no bearer token."
  type = map(object({
    endpoint     = string
    ca_data      = string
    cluster_name = string
    environment  = string
    labels       = optional(map(string), {})
    annotations  = optional(map(string), {})
  }))
  default = {}

  validation {
    condition     = length(distinct([for c in values(var.remote_clusters) : c.cluster_name])) == length(var.remote_clusters)
    error_message = "Each remote_clusters entry must have a unique cluster_name."
  }
}

variable "cluster_labels" {
  type        = map(any)
  description = "Labels to add to argocd cluster secret"
  default     = {}
}

variable "environment" {
  type        = string
  description = "Environment Prod, Development or staging"
  default     = "dev"
}

variable "projects" {
  type = list(object({
    project_name          = string
    project_description   = string
    destination_namespace = optional(string, "*")
    destination_server    = optional(string, "https://kubernetes.default.svc")
    developer_access      = optional(bool, true)
  }))
  description = "List of Projects to Deploy. developer_access = false keeps the project out of the role:developers policy"
  default     = []
}

variable "enable_ui_exec" {
  type        = bool
  description = "Enable Exec through argocd UI"
  default     = false
}

variable "argocd_users" {
  type = map(object({
    role = string
  }))
  description = "List of Users to add to Argocd"
  default     = {}
}

variable "ingress_configurations" {
  type = object({
    enabled     = optional(bool, false)
    class       = optional(string, "nginx")
    tls         = optional(bool, false)
    annotations = optional(map(string), {})
    controller  = optional(string, "generic")
  })
  description = "Configurations to add for argocd ingress"
  default     = {}
  validation {
    condition     = contains(["generic", "aws"], var.ingress_configurations.controller)
    error_message = "controller must be either 'generic' or 'aws'."
  }

  validation {
    condition     = contains(["nginx", "alb"], var.ingress_configurations.class)
    error_message = "class must be either 'nginx' or 'alb'."
  }
}

variable "crossplane_enabled" {
  type        = bool
  description = "Enable Crossplane related Configuration"
  default     = false
}

variable "argocd_resources" {
  type = object({
    controller      = optional(object({ requests = optional(map(string)), limits = optional(map(string)) }))
    repo_server     = optional(object({ requests = optional(map(string)), limits = optional(map(string)) }))
    server          = optional(object({ requests = optional(map(string)), limits = optional(map(string)) }))
    application_set = optional(object({ requests = optional(map(string)), limits = optional(map(string)) }))
    redis           = optional(object({ requests = optional(map(string)), limits = optional(map(string)) }))
  })
  description = "Resource requests/limits per ArgoCD component. Unset components render no resources block."
  default     = {}
  nullable    = false
}
