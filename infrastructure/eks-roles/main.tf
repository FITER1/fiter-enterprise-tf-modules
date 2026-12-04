/*
 * # AWS EKS IAM Role and Policy Terraform Module
 *
 * This module manages AWS IAM roles and policies required for Kubernetes applications running on an [EKS Cluster](https://aws.amazon.com/eks/).
 *
 * It creates IAM roles for various services and assigns the necessary permissions based on predefined policies.
 * Additionally, it allows the use of OIDC for secure access to AWS resources from the Kubernetes service accounts.
 * The module automatically associates the service accounts with the corresponding IAM roles, making it easier to manage permissions at the Kubernetes level.
 * 
 * The IAM policies are generated dynamically based on input policy files and associated with the roles. For additional flexibility, the module supports adding custom policies through the `additional_policies` variable.
 *
 */

resource "aws_iam_policy" "eks_apps_service_account_policy" {
  for_each    = var.additional_policies
  name        = coalesce(each.value.policy_name, "${var.eks_cluster_name}-${each.key}")
  description = coalesce(each.value.policy_description, "Permissions required by the Kubernetes Pods to access AWS Resources")
  policy      = each.value.policy
}

module "eks_iam_role" {
  source               = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version              = "~> 6.0"
  for_each             = local.enabled_service_accounts
  create               = true
  name                 = each.value.role_name
  use_name_prefix      = false
  description          = lookup(each.value, "role_description", null)
  tags                 = lookup(each.value, "role_tags", {})
  trust_condition_test = strcontains(each.value.serviceaccount_name, "*") ? "StringLike" : "StringEquals"

  policies = {
    "${each.key}" = each.value.role_policy_arn[0]
  }

  oidc_providers = {
    this = {
      provider_arn               = var.cluster_provider_arn
      namespace_service_accounts = ["${each.value.namespace}:${each.value.serviceaccount_name}"]
    }
  }
}
