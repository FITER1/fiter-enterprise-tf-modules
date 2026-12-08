variable "customer" {
  type        = string
  description = "(Required) Name of Customer. ex: Fiter"
}

variable "environment" {
  type        = string
  description = "(Required) Environment e.g Dev, Stg, Prod"
}

variable "cluster_version" {
  type        = string
  description = "AWS EKS Cluster Version"
  default     = "1.25"
}

variable "enabled_log_types" {
  description = "EKS control-plane log types to enable"
  type        = list(string)
  default     = ["audit", "api", "authenticator"]
}

variable "common_tags" {
  type        = map(any)
  description = "(Required) Resource Tag"
}

variable "node_groups_attributes" {
  type        = map(any)
  description = "Node Group Properties. Used to Provision EKS node groups"
}

variable "node_security_group_additional_rules" {
  type        = map(any)
  description = "Additional Rules for Node Security Group"
  default     = {}
}

variable "vpc_id" {
  type        = string
  description = "ID of the VPC where the cluster security group will be provisioned"
}
variable "subnets" {
  type        = list(string)
  description = "A list of subnet IDs where the nodes/node groups will be provisioned."
}

variable "cluster_endpoint_public_access" {
  type        = bool
  description = "Indicates whether or not the Amazon EKS public API server endpoint is enabled, set to False to enable only private access via VPN"
  default     = true
}

variable "cluster_endpoint_public_access_cidrs" {
  type        = list(string)
  description = "List of CIDR blocks which can access the Amazon EKS public API server endpoint"
  default     = ["0.0.0.0/0"]
}

variable "assume_role_arn" {
  type        = string
  description = "Terraform Role to Assume"
  default     = ""
}

variable "route_table_ids" {
  type        = list(string)
  description = "Route Table ID for the s3 gateway endpoint if private only cluster is used"
  default     = []
}

variable "enable_private_zone" {
  description = "Enable Private Route53 Zone"
  type        = bool
  default     = false
}

variable "additional_cluster_policies" {
  type        = map(any)
  description = "Additional Policies to attach to the EKS Cluster"
  default     = {}
}

variable "private_zone_host_name" {
  description = "Private Route53 Zone Host Name"
  type        = string
  default     = "fineract.internal"
}

variable "eks_access_entries" {
  type = map(object({
    principal_arn     = string
    kubernetes_groups = optional(list(string))
    type              = optional(string, "STANDARD")
    user_name         = optional(string)
    tags              = optional(map(string), {})
    policy_associations = optional(map(object({
      policy_arn = string
      access_scope = object({
        type       = string
        namespaces = optional(list(string))
      })
    })), {})
  }))
  description = "Map of EKS Access Entries"
  default     = {}
}

variable "disable_api_termination" {
  type        = bool
  description = "If true, enables termination protection on the EKS cluster EC2 instances"
  default     = true
}

variable "authentication_mode" {
  type        = string
  description = "Authentication Mode for EKS Cluster"
  default     = "API_AND_CONFIG_MAP"
}

variable "kms_key_rotation_days" {
  type        = number
  description = "Number of days to rotate the KMS key for EKS managed node group volume encryption"
  default     = 365
}

variable "karpenter_namespace" {
  type        = string
  description = "Namespace for Pod Identity Mapping"
  default     = "karpenter"
}

variable "karpenter_service_account" {
  type        = string
  description = "Service Account for Pod Identity Mapping"
  default     = "karpenter"
}

variable "create_cluster_iam_role" {
  type        = bool
  description = "Create the cluster IAM role. Set false and pass cluster_iam_role_arn to adopt an existing role (additional_cluster_policies is then ignored)"
  default     = true
}

variable "cluster_iam_role_arn" {
  type        = string
  description = "ARN of an existing cluster IAM role; used when create_cluster_iam_role is false"
  default     = null
}

variable "create_secrets_kms_key" {
  type        = bool
  description = "Create a KMS key and enable envelope encryption of cluster secrets. Enabling on an existing cluster is irreversible; setting false on a cluster that already has secrets encryption forces cluster replacement"
  default     = true
}

variable "create_cluster_security_group" {
  type        = bool
  description = "Create the cluster security group. Set false and pass cluster_security_group_id to use an existing one (module-managed rules, incl. the bastion 443 rule, are then not created)"
  default     = true
}

variable "cluster_security_group_id" {
  type        = string
  description = "ID of an existing cluster security group; used when create_cluster_security_group is false"
  default     = ""
}

variable "cluster_security_group_description" {
  type        = string
  description = "Description of the cluster security group (ForceNew on the security group)"
  default     = "The security group of the NK EKS cluster"
}

variable "create_node_security_group" {
  type        = bool
  description = "Create the node security group. Set false and pass node_security_group_id to use an existing one"
  default     = true
}

variable "node_security_group_id" {
  type        = string
  description = "ID of an existing node security group; used when create_node_security_group is false"
  default     = ""
}

variable "create_primary_security_group_tags" {
  type        = bool
  description = "Tag the cluster primary security group with the cluster tags"
  default     = true
}

variable "enable_cluster_creator_admin_permissions" {
  type        = bool
  description = "Add the Terraform caller as cluster admin through an access entry"
  default     = true
}

variable "addon_versions" {
  type        = map(string)
  description = "Pinned addon versions keyed by addon name (vpc-cni, coredns, kube-proxy, aws-ebs-csi-driver). Unlisted addons use most_recent"
  default     = {}
}

variable "enable_vpc_cni_prefix_delegation" {
  type        = bool
  description = "Set ENABLE_PREFIX_DELEGATION on the vpc-cni addon"
  default     = true
}

variable "enable_pod_identity_agent_addon" {
  type        = bool
  description = "Install the eks-pod-identity-agent addon"
  default     = true
}

variable "enable_ebs_csi_irsa" {
  type        = bool
  description = "Create the EBS CSI IRSA role and attach it to the aws-ebs-csi-driver addon"
  default     = true
}

variable "ebs_csi_role_arn" {
  type        = string
  description = "Existing IAM role ARN for the aws-ebs-csi-driver addon. Overrides the module-created IRSA role when set"
  default     = null

  validation {
    condition     = var.ebs_csi_role_arn == null || can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:role/", var.ebs_csi_role_arn))
    error_message = "ebs_csi_role_arn must be null or an IAM role ARN."
  }
}

variable "addon_resolve_conflicts_on_update" {
  type        = string
  description = "resolve_conflicts_on_update applied to all EKS addons"
  default     = "OVERWRITE"

  validation {
    condition     = contains(["NONE", "OVERWRITE", "PRESERVE"], var.addon_resolve_conflicts_on_update)
    error_message = "Must be one of NONE, OVERWRITE, PRESERVE."
  }
}

variable "enable_ebs_encryption" {
  type        = bool
  description = "Create the EBS KMS keys and policy and encrypt node root volumes with them. Set false only on new or adopted clusters: on an existing cluster it schedules deletion of the EBS KMS keys, making volumes encrypted with them unreadable"
  default     = true
}

variable "enable_karpenter" {
  type        = bool
  description = "Create the Karpenter IAM, SQS and access entry resources"
  default     = true
}

variable "cluster_iam_role_use_name_prefix" {
  type        = bool
  description = "Use name_prefix for the cluster IAM role; set false when <customer>-<environment>-role- exceeds 38 chars"
  default     = true
}

variable "ebs_csi_iam_role_use_name_prefix" {
  type        = bool
  description = "Use name_prefix for the EBS CSI IRSA role; set false when <customer>-<environment>-aws-ebs-csi- exceeds 38 chars"
  default     = true
}

variable "karpenter_node_iam_role_use_name_prefix" {
  type        = bool
  description = "Use name_prefix for the Karpenter node IAM role; set false when the generated prefix exceeds 38 chars"
  default     = true
}
