/**
 * # AWS EKS Terraform Module
 *
 * This module provisions an [Amazon Elastic Kubernetes Service (EKS)](https://aws.amazon.com/eks/) cluster on AWS.
 *
 * The following resources are created as part of the module:
 * - EKS Cluster: Managed Kubernetes control plane.
 * - Node Groups: Managed or self-managed worker nodes.
 * - IAM Roles and Policies: Configured for cluster, node group, and Kubernetes integration.
 * - VPC Endpoints: Optional private access for clusters with public endpoint disabled.
 * - Cluster Add-ons: Core DNS, VPC CNI, kube-proxy, and AWS EBS CSI driver.
 * - Security Groups: Configured for cluster and node group communication.
 * - S3 Logging Bucket: Optional centralized storage for EKS logging.
 * - KMS Encryption: Enabled for cluster secrets and node group storage.
 * 
 * This module also supports creating fully private clusters, managing AWS Auth for RBAC, and deploying additional integrations such as Karpenter and Helm deployers.
 */

# ------------------------------------------------------------------------------
# eks module
# ------------------------------------------------------------------------------
# support for assume role and other

data "aws_caller_identity" "current" {
  lifecycle {
    precondition {
      condition     = var.create_cluster_iam_role || var.cluster_iam_role_arn != null
      error_message = "cluster_iam_role_arn is required when create_cluster_iam_role is false."
    }
    precondition {
      condition     = var.create_cluster_security_group || var.cluster_security_group_id != ""
      error_message = "cluster_security_group_id is required when create_cluster_security_group is false."
    }
    precondition {
      condition     = var.create_node_security_group || var.node_security_group_id != ""
      error_message = "node_security_group_id is required when create_node_security_group is false."
    }
  }
}

provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    # This requires the awscli to be installed locally where Terraform is executed
    args = local.args
  }
}

module "eks" {
  source             = "terraform-aws-modules/eks/aws"
  version            = "~> 21.0"
  name               = local.cluster_name
  kubernetes_version = var.cluster_version
  subnet_ids         = var.subnets
  vpc_id             = var.vpc_id
  enable_irsa        = true
  enabled_log_types  = var.enabled_log_types

  addons = merge({
    coredns = merge({
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = var.addon_resolve_conflicts_on_update
      configuration_values = var.enable_private_zone ? jsonencode({
        corefile = <<-EOT
          .:53 {
              errors
              health {
                  lameduck 5s
                }
              ready
              kubernetes cluster.local in-addr.arpa ip6.arpa {
                pods insecure
                fallthrough in-addr.arpa ip6.arpa
              }
              prometheus :9153
              forward . /etc/resolv.conf
              cache 30
              loop
              reload
              loadbalance
            ${var.private_zone_host_name}:53 {
              errors
              cache 30
              forward . 169.254.169.253
            }  
          }
          EOT
      }) : null
    }, lookup(var.addon_versions, "coredns", null) != null ? { addon_version = var.addon_versions["coredns"] } : { most_recent = true })
    kube-proxy = merge({
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = var.addon_resolve_conflicts_on_update
    }, lookup(var.addon_versions, "kube-proxy", null) != null ? { addon_version = var.addon_versions["kube-proxy"] } : { most_recent = true })
    vpc-cni = merge({
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = var.addon_resolve_conflicts_on_update
      before_compute              = true
      configuration_values = var.enable_vpc_cni_prefix_delegation ? jsonencode({
        env = {
          ENABLE_PREFIX_DELEGATION = "true"
        }
      }) : null
    }, lookup(var.addon_versions, "vpc-cni", null) != null ? { addon_version = var.addon_versions["vpc-cni"] } : { most_recent = true })
    aws-ebs-csi-driver = merge({
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = var.addon_resolve_conflicts_on_update
      service_account_role_arn    = var.ebs_csi_role_arn != null ? var.ebs_csi_role_arn : (var.enable_ebs_csi_irsa ? module.aws_ebs_csi_iam_service_account.arn : null)
    }, lookup(var.addon_versions, "aws-ebs-csi-driver", null) != null ? { addon_version = var.addon_versions["aws-ebs-csi-driver"] } : { most_recent = true })
    }, var.enable_pod_identity_agent_addon ? {
    eks-pod-identity-agent = {
      resolve_conflicts_on_create = "OVERWRITE"
      resolve_conflicts_on_update = var.addon_resolve_conflicts_on_update
      most_recent                 = true
      before_compute              = true
    }
  } : {})

  kms_key_administrators     = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
  security_group_description = var.cluster_security_group_description
  security_group_name        = "${local.prefix}-sg"
  prefix_separator           = "-"
  iam_role_name              = "${local.prefix}-role"
  iam_role_use_name_prefix   = var.cluster_iam_role_use_name_prefix

  endpoint_public_access       = var.cluster_endpoint_public_access
  endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs

  create_iam_role                          = var.create_cluster_iam_role
  iam_role_arn                             = var.cluster_iam_role_arn
  create_kms_key                           = var.create_secrets_kms_key
  encryption_config                        = var.create_secrets_kms_key ? { resources = ["secrets"] } : null
  create_security_group                    = var.create_cluster_security_group
  security_group_id                        = var.cluster_security_group_id
  create_node_security_group               = var.create_node_security_group
  node_security_group_id                   = var.node_security_group_id
  create_primary_security_group_tags       = var.create_primary_security_group_tags
  enable_cluster_creator_admin_permissions = var.enable_cluster_creator_admin_permissions
  access_entries                           = var.eks_access_entries
  authentication_mode                      = var.authentication_mode
  eks_managed_node_groups = {
    for key, value in var.node_groups_attributes :
    key => {
      name                       = lookup(value, "use_name_prefix", true) ? null : lookup(value, "name", null)
      use_name_prefix            = lookup(value, "use_name_prefix", true)
      create_iam_role            = lookup(value, "create_iam_role", true)
      iam_role_arn               = lookup(value, "iam_role_arn", null)
      create_launch_template     = lookup(value, "create_launch_template", true)
      use_custom_launch_template = lookup(value, "use_custom_launch_template", true)
      update_config              = lookup(value, "update_config", { max_unavailable_percentage = 33 })
      ami_type                   = value["ami_type"]
      min_size                   = value["min_size"]
      max_size                   = value["max_size"]
      desired_size               = value["desired_size"]
      disk_size                  = value["disk_size"]
      taints                     = lookup(value, "taints", {})
      subnet_ids                 = lookup(value, "subnet_ids", var.subnets)

      disable_api_termination        = var.disable_api_termination
      instance_types                 = value["instance_types"]
      capacity_type                  = value["capacity_type"]
      pre_bootstrap_user_data        = lookup(value, "pre_bootstrap_user_data", "")
      use_latest_ami_release_version = lookup(value, "use_latest_ami_release_version", false)
      metadata_options = lookup(value, "metadata_options", {
        http_endpoint               = "enabled"
        http_tokens                 = "required"
        http_put_response_hop_limit = 2
      })
      block_device_mappings = lookup(value, "block_device_mappings", {
        root_volume = {
          device_name = "/dev/xvda"
          ebs = {
            delete_on_termination      = true
            encrypted                  = true
            iops                       = 3000
            kms_key_id                 = var.enable_ebs_encryption ? module.ebs_kms_key.key_arn : null
            volume_initialization_rate = 100
            volume_size                = 75
            volume_type                = "gp3"
          }
        }
      })
      enable_monitoring = lookup(value, "enable_monitoring", false)
      tags              = lookup(value, "tags", {})
    }
  }

  iam_role_additional_policies = merge({
    AmazonSSMManagedInstanceCore       = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
    AmazonEC2ContainerRegistryReadOnly = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  }, var.additional_cluster_policies)

  node_security_group_additional_rules = merge(local.node_security_group_rules, var.node_security_group_additional_rules)
  security_group_additional_rules = {
    ingress_bastion = {
      description = "Allow access from Bastion Host"
      type        = "ingress"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = var.cluster_endpoint_public_access_cidrs
    }
  }

  tags = merge(var.common_tags, {
    "karpenter.sh/discovery" = local.cluster_name
  })
}

module "ebs_kms_key" {
  create  = var.enable_ebs_encryption
  source  = "terraform-aws-modules/kms/aws"
  version = "~> 4.0"

  description = "Customer managed key to encrypt EKS managed node group volumes"

  # Policy
  key_administrators = [
    "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${local.cluster_name}-ghdeploy-role-terraform"
  ]

  key_service_roles_for_autoscaling = [
    # required for the ASG to manage encrypted volumes for nodes
    "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/autoscaling.amazonaws.com/AWSServiceRoleForAutoScaling",
    # required for the cluster / persistentvolume-controller to create encrypted PVCs
    coalesce(module.eks.cluster_iam_role_arn, var.cluster_iam_role_arn),
  ]

  # Aliases
  aliases = ["eks/${local.prefix}/ebs"]

  tags = var.common_tags
}

##############################
# EBS CSI Role
##############################

resource "aws_kms_key" "gp3_kms" {
  count                   = var.enable_ebs_encryption ? 1 : 0
  description             = "KMS key for ${module.eks.cluster_name} EBS volumes"
  deletion_window_in_days = 10
  rotation_period_in_days = var.kms_key_rotation_days
  enable_key_rotation     = true
}

# policy for gp3 and gp3 encrypted storage using EBS CSI Driver
data "aws_iam_policy_document" "aws_ebs_csi_driver_encryption" {
  count   = var.enable_ebs_encryption ? 1 : 0
  version = "2012-10-17"
  statement {
    effect = "Allow"
    actions = [
      "kms:CreateGrant",
      "kms:ListGrants",
      "kms:RevokeGrant"
    ]
    resources = [aws_kms_key.gp3_kms[0].arn]
    condition {
      test     = "Bool"
      variable = "kms:GrantIsForAWSResource"
      values   = ["true"]
    }
  }
  statement {
    effect = "Allow"
    actions = [
      "kms:Encrypt",
      "kms:Decrypt",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:DescribeKey"
    ]
    resources = [aws_kms_key.gp3_kms[0].arn]
  }
}

resource "aws_iam_policy" "aws_ebs_csi" {
  count       = var.enable_ebs_encryption ? 1 : 0
  name_prefix = "${local.prefix}-aws-ebs-csi"
  description = "Ebs policy for cluster ${local.prefix}"
  policy      = data.aws_iam_policy_document.aws_ebs_csi_driver_encryption[0].json
}

module "aws_ebs_csi_iam_service_account" {
  source                = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version               = "~> 6.0"
  create                = var.enable_ebs_csi_irsa
  attach_ebs_csi_policy = true
  name                  = "${local.prefix}-aws-ebs-csi"
  use_name_prefix       = var.ebs_csi_iam_role_use_name_prefix
  oidc_providers = {
    this = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:ebs-csi-controller-sa"]
    }
  }
}

module "karpenter" {
  create  = var.enable_karpenter
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "~> 21.0"

  cluster_name                    = module.eks.cluster_name
  create_pod_identity_association = true
  create_instance_profile         = true
  create_access_entry             = true
  namespace                       = var.karpenter_namespace
  enable_inline_policy            = true
  service_account                 = var.karpenter_service_account
  node_iam_role_use_name_prefix   = var.karpenter_node_iam_role_use_name_prefix
  node_iam_role_additional_policies = merge({
    AmazonSSMManagedInstanceCore = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  }, var.additional_cluster_policies)
  tags = var.common_tags
}

moved {
  from = aws_kms_key.gp3_kms
  to   = aws_kms_key.gp3_kms[0]
}

moved {
  from = aws_iam_policy.aws_ebs_csi
  to   = aws_iam_policy.aws_ebs_csi[0]
}
