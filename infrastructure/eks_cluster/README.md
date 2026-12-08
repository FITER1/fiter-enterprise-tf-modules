<!-- BEGIN_TF_DOCS -->
# AWS EKS Terraform Module

This module provisions an [Amazon Elastic Kubernetes Service (EKS)](https://aws.amazon.com/eks/) cluster on AWS.

The following resources are created as part of the module:
- EKS Cluster: Managed Kubernetes control plane.
- Node Groups: Managed or self-managed worker nodes.
- IAM Roles and Policies: Configured for cluster, node group, and Kubernetes integration.
- VPC Endpoints: Optional private access for clusters with public endpoint disabled.
- Cluster Add-ons: Core DNS, VPC CNI, kube-proxy, and AWS EBS CSI driver.
- Security Groups: Configured for cluster and node group communication.
- S3 Logging Bucket: Optional centralized storage for EKS logging.
- KMS Encryption: Enabled for cluster secrets and node group storage.

This module also supports creating fully private clusters, managing AWS Auth for RBAC, and deploying additional integrations such as Karpenter and Helm deployers.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.5 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |
| <a name="requirement_kubernetes"></a> [kubernetes](#requirement\_kubernetes) | >= 2.10 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 6.0 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
# EKS cluster with a managed node group.
# The VPC module is referenced as a local relative path dependency.

# --- Dependencies ---

module "vpc" {
  source      = "./../../vpc"
  environment = "dev"
  customer    = "example-customer"
  vpc_cidr    = "10.0.0.0/16"
  common_tags = { Name = "example-customer-dev", Environment = "dev" }
}

# --- EKS Cluster ---

module "eks" {
  source = "../"

  environment     = "dev"
  customer        = "example-customer"
  cluster_version = "1.31" # update to the latest supported EKS version as needed
  common_tags     = { Name = "example-customer-dev", Environment = "dev" }

  # Networking — wired from VPC dependency
  vpc_id                               = module.vpc.vpc_id
  subnets                              = module.vpc.private_subnets
  route_table_ids                      = module.vpc.private_route_table_ids
  node_security_group_additional_rules = {}

  # Opt-in: pin addons and skip optional components (defaults keep them enabled)
  addon_versions = {
    "coredns" = "v1.11.4-eksbuild.2"
  }
  enable_karpenter = true

  # Cluster API endpoint access
  cluster_endpoint_public_access       = true
  cluster_endpoint_public_access_cidrs = ["0.0.0.0/0"] # restrict to your corporate egress IPs in production

  # Node groups
  node_groups_attributes = {
    general = {
      name                    = "example-customer-dev-general"
      instance_types          = ["t3a.medium"] # right-size for your workloads
      capacity_type           = "ON_DEMAND"
      ami_type                = "AL2_x86_64"
      taints                  = []
      max_size                = 5
      min_size                = 1
      desired_size            = 2
      disk_size               = 50
      subnet_ids              = module.vpc.private_subnets
      pre_bootstrap_user_data = ""
    }
  }
}
```

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_aws_ebs_csi_iam_service_account"></a> [aws\_ebs\_csi\_iam\_service\_account](#module\_aws\_ebs\_csi\_iam\_service\_account) | terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts | ~> 6.0 |
| <a name="module_ebs_kms_key"></a> [ebs\_kms\_key](#module\_ebs\_kms\_key) | terraform-aws-modules/kms/aws | ~> 4.0 |
| <a name="module_eks"></a> [eks](#module\_eks) | terraform-aws-modules/eks/aws | ~> 21.0 |
| <a name="module_karpenter"></a> [karpenter](#module\_karpenter) | terraform-aws-modules/eks/aws//modules/karpenter | ~> 21.0 |

## Resources

| Name | Type |
|------|------|
| [aws_iam_policy.aws_ebs_csi](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_kms_key.gp3_kms](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.aws_ebs_csi_driver_encryption](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_additional_cluster_policies"></a> [additional\_cluster\_policies](#input\_additional\_cluster\_policies) | Additional Policies to attach to the EKS Cluster | `map(any)` | `{}` | no |
| <a name="input_addon_resolve_conflicts_on_update"></a> [addon\_resolve\_conflicts\_on\_update](#input\_addon\_resolve\_conflicts\_on\_update) | resolve\_conflicts\_on\_update applied to all EKS addons | `string` | `"OVERWRITE"` | no |
| <a name="input_addon_versions"></a> [addon\_versions](#input\_addon\_versions) | Pinned addon versions keyed by addon name (vpc-cni, coredns, kube-proxy, aws-ebs-csi-driver). Unlisted addons use most\_recent | `map(string)` | `{}` | no |
| <a name="input_assume_role_arn"></a> [assume\_role\_arn](#input\_assume\_role\_arn) | Terraform Role to Assume | `string` | `""` | no |
| <a name="input_authentication_mode"></a> [authentication\_mode](#input\_authentication\_mode) | Authentication Mode for EKS Cluster | `string` | `"API_AND_CONFIG_MAP"` | no |
| <a name="input_cluster_endpoint_public_access"></a> [cluster\_endpoint\_public\_access](#input\_cluster\_endpoint\_public\_access) | Indicates whether or not the Amazon EKS public API server endpoint is enabled, set to False to enable only private access via VPN | `bool` | `true` | no |
| <a name="input_cluster_endpoint_public_access_cidrs"></a> [cluster\_endpoint\_public\_access\_cidrs](#input\_cluster\_endpoint\_public\_access\_cidrs) | List of CIDR blocks which can access the Amazon EKS public API server endpoint | `list(string)` | <pre>[<br/>  "0.0.0.0/0"<br/>]</pre> | no |
| <a name="input_cluster_iam_role_arn"></a> [cluster\_iam\_role\_arn](#input\_cluster\_iam\_role\_arn) | ARN of an existing cluster IAM role; used when create\_cluster\_iam\_role is false | `string` | `null` | no |
| <a name="input_cluster_iam_role_use_name_prefix"></a> [cluster\_iam\_role\_use\_name\_prefix](#input\_cluster\_iam\_role\_use\_name\_prefix) | Use name\_prefix for the cluster IAM role; set false when <customer>-<environment>-role- exceeds 38 chars | `bool` | `true` | no |
| <a name="input_cluster_security_group_description"></a> [cluster\_security\_group\_description](#input\_cluster\_security\_group\_description) | Description of the cluster security group (ForceNew on the security group) | `string` | `"The security group of the NK EKS cluster"` | no |
| <a name="input_cluster_security_group_id"></a> [cluster\_security\_group\_id](#input\_cluster\_security\_group\_id) | ID of an existing cluster security group; used when create\_cluster\_security\_group is false | `string` | `""` | no |
| <a name="input_cluster_version"></a> [cluster\_version](#input\_cluster\_version) | AWS EKS Cluster Version | `string` | `"1.25"` | no |
| <a name="input_common_tags"></a> [common\_tags](#input\_common\_tags) | (Required) Resource Tag | `map(any)` | n/a | yes |
| <a name="input_create_cluster_iam_role"></a> [create\_cluster\_iam\_role](#input\_create\_cluster\_iam\_role) | Create the cluster IAM role. Set false and pass cluster\_iam\_role\_arn to adopt an existing role (additional\_cluster\_policies is then ignored) | `bool` | `true` | no |
| <a name="input_create_cluster_security_group"></a> [create\_cluster\_security\_group](#input\_create\_cluster\_security\_group) | Create the cluster security group. Set false and pass cluster\_security\_group\_id to use an existing one (module-managed rules, incl. the bastion 443 rule, are then not created) | `bool` | `true` | no |
| <a name="input_create_node_security_group"></a> [create\_node\_security\_group](#input\_create\_node\_security\_group) | Create the node security group. Set false and pass node\_security\_group\_id to use an existing one | `bool` | `true` | no |
| <a name="input_create_primary_security_group_tags"></a> [create\_primary\_security\_group\_tags](#input\_create\_primary\_security\_group\_tags) | Tag the cluster primary security group with the cluster tags | `bool` | `true` | no |
| <a name="input_create_secrets_kms_key"></a> [create\_secrets\_kms\_key](#input\_create\_secrets\_kms\_key) | Create a KMS key and enable envelope encryption of cluster secrets. Enabling on an existing cluster is irreversible; setting false on a cluster that already has secrets encryption forces cluster replacement | `bool` | `true` | no |
| <a name="input_customer"></a> [customer](#input\_customer) | (Required) Name of Customer. ex: Fiter | `string` | n/a | yes |
| <a name="input_disable_api_termination"></a> [disable\_api\_termination](#input\_disable\_api\_termination) | If true, enables termination protection on the EKS cluster EC2 instances | `bool` | `true` | no |
| <a name="input_ebs_csi_iam_role_use_name_prefix"></a> [ebs\_csi\_iam\_role\_use\_name\_prefix](#input\_ebs\_csi\_iam\_role\_use\_name\_prefix) | Use name\_prefix for the EBS CSI IRSA role; set false when <customer>-<environment>-aws-ebs-csi- exceeds 38 chars | `bool` | `true` | no |
| <a name="input_ebs_csi_role_arn"></a> [ebs\_csi\_role\_arn](#input\_ebs\_csi\_role\_arn) | Existing IAM role ARN for the aws-ebs-csi-driver addon. Overrides the module-created IRSA role when set | `string` | `null` | no |
| <a name="input_eks_access_entries"></a> [eks\_access\_entries](#input\_eks\_access\_entries) | Map of EKS Access Entries | <pre>map(object({<br/>    principal_arn     = string<br/>    kubernetes_groups = optional(list(string))<br/>    type              = optional(string, "STANDARD")<br/>    user_name         = optional(string)<br/>    tags              = optional(map(string), {})<br/>    policy_associations = optional(map(object({<br/>      policy_arn = string<br/>      access_scope = object({<br/>        type       = string<br/>        namespaces = optional(list(string))<br/>      })<br/>    })), {})<br/>  }))</pre> | `{}` | no |
| <a name="input_enable_cluster_creator_admin_permissions"></a> [enable\_cluster\_creator\_admin\_permissions](#input\_enable\_cluster\_creator\_admin\_permissions) | Add the Terraform caller as cluster admin through an access entry | `bool` | `true` | no |
| <a name="input_enable_ebs_csi_irsa"></a> [enable\_ebs\_csi\_irsa](#input\_enable\_ebs\_csi\_irsa) | Create the EBS CSI IRSA role and attach it to the aws-ebs-csi-driver addon | `bool` | `true` | no |
| <a name="input_enable_ebs_encryption"></a> [enable\_ebs\_encryption](#input\_enable\_ebs\_encryption) | Create the EBS KMS keys and policy and encrypt node root volumes with them. Set false only on new or adopted clusters: on an existing cluster it schedules deletion of the EBS KMS keys, making volumes encrypted with them unreadable | `bool` | `true` | no |
| <a name="input_enable_karpenter"></a> [enable\_karpenter](#input\_enable\_karpenter) | Create the Karpenter IAM, SQS and access entry resources | `bool` | `true` | no |
| <a name="input_enable_pod_identity_agent_addon"></a> [enable\_pod\_identity\_agent\_addon](#input\_enable\_pod\_identity\_agent\_addon) | Install the eks-pod-identity-agent addon | `bool` | `true` | no |
| <a name="input_enable_private_zone"></a> [enable\_private\_zone](#input\_enable\_private\_zone) | Enable Private Route53 Zone | `bool` | `false` | no |
| <a name="input_enable_vpc_cni_prefix_delegation"></a> [enable\_vpc\_cni\_prefix\_delegation](#input\_enable\_vpc\_cni\_prefix\_delegation) | Set ENABLE\_PREFIX\_DELEGATION on the vpc-cni addon | `bool` | `true` | no |
| <a name="input_enabled_log_types"></a> [enabled\_log\_types](#input\_enabled\_log\_types) | EKS control-plane log types to enable | `list(string)` | <pre>[<br/>  "audit",<br/>  "api",<br/>  "authenticator"<br/>]</pre> | no |
| <a name="input_environment"></a> [environment](#input\_environment) | (Required) Environment e.g Dev, Stg, Prod | `string` | n/a | yes |
| <a name="input_karpenter_namespace"></a> [karpenter\_namespace](#input\_karpenter\_namespace) | Namespace for Pod Identity Mapping | `string` | `"karpenter"` | no |
| <a name="input_karpenter_node_iam_role_use_name_prefix"></a> [karpenter\_node\_iam\_role\_use\_name\_prefix](#input\_karpenter\_node\_iam\_role\_use\_name\_prefix) | Use name\_prefix for the Karpenter node IAM role; set false when the generated prefix exceeds 38 chars | `bool` | `true` | no |
| <a name="input_karpenter_service_account"></a> [karpenter\_service\_account](#input\_karpenter\_service\_account) | Service Account for Pod Identity Mapping | `string` | `"karpenter"` | no |
| <a name="input_kms_key_rotation_days"></a> [kms\_key\_rotation\_days](#input\_kms\_key\_rotation\_days) | Number of days to rotate the KMS key for EKS managed node group volume encryption | `number` | `365` | no |
| <a name="input_node_groups_attributes"></a> [node\_groups\_attributes](#input\_node\_groups\_attributes) | Node Group Properties. Used to Provision EKS node groups | `map(any)` | n/a | yes |
| <a name="input_node_security_group_additional_rules"></a> [node\_security\_group\_additional\_rules](#input\_node\_security\_group\_additional\_rules) | Additional Rules for Node Security Group | `map(any)` | `{}` | no |
| <a name="input_node_security_group_id"></a> [node\_security\_group\_id](#input\_node\_security\_group\_id) | ID of an existing node security group; used when create\_node\_security\_group is false | `string` | `""` | no |
| <a name="input_private_zone_host_name"></a> [private\_zone\_host\_name](#input\_private\_zone\_host\_name) | Private Route53 Zone Host Name | `string` | `"fineract.internal"` | no |
| <a name="input_route_table_ids"></a> [route\_table\_ids](#input\_route\_table\_ids) | Route Table ID for the s3 gateway endpoint if private only cluster is used | `list(string)` | `[]` | no |
| <a name="input_subnets"></a> [subnets](#input\_subnets) | A list of subnet IDs where the nodes/node groups will be provisioned. | `list(string)` | n/a | yes |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | ID of the VPC where the cluster security group will be provisioned | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_cluster_arn"></a> [cluster\_arn](#output\_cluster\_arn) | value of the cluster ARN |
| <a name="output_cluster_certificate_authority_data"></a> [cluster\_certificate\_authority\_data](#output\_cluster\_certificate\_authority\_data) | n/a |
| <a name="output_cluster_endpoint"></a> [cluster\_endpoint](#output\_cluster\_endpoint) | n/a |
| <a name="output_cluster_name"></a> [cluster\_name](#output\_cluster\_name) | value of the cluster name |
| <a name="output_cluster_oidc_issuer_url"></a> [cluster\_oidc\_issuer\_url](#output\_cluster\_oidc\_issuer\_url) | value of the cluster OIDC issuer URL |
| <a name="output_karpenter_instance_profile"></a> [karpenter\_instance\_profile](#output\_karpenter\_instance\_profile) | value of the Karpenter instance profile name |
| <a name="output_karpenter_queue_name"></a> [karpenter\_queue\_name](#output\_karpenter\_queue\_name) | value of the Karpenter queue name |
| <a name="output_karpenter_role_arn"></a> [karpenter\_role\_arn](#output\_karpenter\_role\_arn) | value of the Karpenter IAM role ARN |
| <a name="output_managed_group"></a> [managed\_group](#output\_managed\_group) | value of the managed node group |
| <a name="output_node_security_group_id"></a> [node\_security\_group\_id](#output\_node\_security\_group\_id) | value of the node security group ID |
| <a name="output_node_security_group_ids"></a> [node\_security\_group\_ids](#output\_node\_security\_group\_ids) | value of the node security group ID |
| <a name="output_oidc_provider_arn"></a> [oidc\_provider\_arn](#output\_oidc\_provider\_arn) | value of the OIDC provider ARN |
<!-- END_TF_DOCS -->