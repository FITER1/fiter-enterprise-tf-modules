<!-- BEGIN_TF_DOCS -->
# Identity Center Module

Manages IAM Identity Center permission sets, account assignments and, in `builtin` mode, groups, users and group memberships. Run it in the management account, or in the Identity Center delegated administrator account. A delegated administrator cannot modify permission sets that were provisioned from the management account.

`create = false` plans nothing.

## Console-only prerequisites

The aws provider has no resource that creates an organization instance, and `sso-admin CreateInstance` rejects the management account (it only creates account instances). The instance is therefore read with `aws_ssoadmin_instances` and is never created here. Before the first apply, an operator must in the console:

- enable IAM Identity Center with an organization instance in the management account. The region and the KMS key are fixed when it is enabled.
- optionally register a delegated administrator account for Identity Center.
- for `identity_source = "external"`, connect the external identity provider and set up SCIM provisioning.
- require MFA. MFA enforcement is an instance setting configured in the console (Settings, Authentication, Multi-factor authentication) and is not managed here. Prefer phishing-resistant methods.

If no instance is visible in the provider region the plan fails with a postcondition on `aws_ssoadmin_instances`. Set `expected_region` to the region the instance was enabled in to fail early when the provider points elsewhere.

## Identity sources

- `builtin` (default): `groups` create `aws_identitystore_group`, `users` create `aws_identitystore_user` and `group_memberships` create `aws_identitystore_group_membership`. There are no default users or groups; supply every identity through the inputs.
- `external`: no `aws_identitystore_user`, `aws_identitystore_group` or `aws_identitystore_group_membership` resources are planned. Each entry in `groups` is resolved by `display_name` with `data.aws_identitystore_group`. The lookups fail at plan time until the identity provider SCIM sync has created the groups. `users` and `group_memberships` must be empty.

## Permission sets

`permission_sets` defaults to three sets. Callers should override it to fit their accounts; a supplied map replaces the defaults entirely.

| Name | Session | Managed policies |
| --- | --- | --- |
| `governance` | `PT1H` | `AWSOrganizationsFullAccess`, `job-function/Billing`, `AWSCloudTrail_ReadOnlyAccess` |
| `production-admin` | `PT1H` | `AdministratorAccess` |
| `development-admin` | `PT4H` | `AdministratorAccess` |

Each set can also carry an `inline_policy` JSON document and `customer_managed_policies` (name and optional path, which must exist in every assigned account).

## Account assignments

`account_assignments` assigns a group (key of `groups`) a permission set (key of `permission_sets`) in an account. No assignments are created by default. AWS guidance is to avoid assigning access in the management account beyond what governance needs.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.74.0 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
# Built-in identity store with one admin group, assigned to the production and development accounts.
# Enable the IAM Identity Center organization instance in the management account console first.
# Users are not created here; add them through the users and group_memberships inputs, or set
# identity_source = "external" to resolve groups synced from an identity provider.

provider "aws" {
  region = "us-east-1"
}

module "identity_center" {
  source = "../"

  expected_region = "us-east-1"

  groups = {
    admins = {
      display_name = "platform-admins"
      description  = "Platform administrators"
    }
  }

  account_assignments = [
    { group = "admins", permission_set = "production-admin", account_id = "111111111111" },
    { group = "admins", permission_set = "development-admin", account_id = "222222222222" },
  ]

  tags = {
    Environment = "management"
  }
}
```

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_identitystore_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/identitystore_group) | resource |
| [aws_identitystore_group_membership.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/identitystore_group_membership) | resource |
| [aws_identitystore_user.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/identitystore_user) | resource |
| [aws_ssoadmin_account_assignment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_account_assignment) | resource |
| [aws_ssoadmin_customer_managed_policy_attachment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_customer_managed_policy_attachment) | resource |
| [aws_ssoadmin_managed_policy_attachment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_managed_policy_attachment) | resource |
| [aws_ssoadmin_permission_set.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_permission_set) | resource |
| [aws_ssoadmin_permission_set_inline_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssoadmin_permission_set_inline_policy) | resource |
| [aws_identitystore_group.external](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/identitystore_group) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |
| [aws_ssoadmin_instances.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/ssoadmin_instances) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_account_assignments"></a> [account\_assignments](#input\_account\_assignments) | List of assignments of a group (key of groups) to a permission set (key of permission\_sets) in an AWS account. Empty by default. Avoid assigning workload access to the management account. | <pre>list(object({<br/>    group          = string<br/>    permission_set = string<br/>    account_id     = string<br/>  }))</pre> | `[]` | no |
| <a name="input_create"></a> [create](#input\_create) | Master toggle. When false the module plans no resources or data sources and outputs are null or empty. | `bool` | `true` | no |
| <a name="input_expected_region"></a> [expected\_region](#input\_expected\_region) | Region the Identity Center instance was enabled in. When set, the plan fails if the provider region differs. Null skips the check. | `string` | `null` | no |
| <a name="input_group_memberships"></a> [group\_memberships](#input\_group\_memberships) | List of user and group keys (keys of users and groups) to add as group memberships. Builtin mode only. | <pre>list(object({<br/>    user  = string<br/>    group = string<br/>  }))</pre> | `[]` | no |
| <a name="input_groups"></a> [groups](#input\_groups) | Map of key to group. In builtin mode the groups are created; in external mode each display\_name is looked up and must already exist. | <pre>map(object({<br/>    display_name = string<br/>    description  = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_identity_source"></a> [identity\_source](#input\_identity\_source) | `builtin` manages groups, users and memberships in the Identity Center identity store. `external` plans none of them and looks groups up by display name (the identity provider SCIM sync must have created them). | `string` | `"builtin"` | no |
| <a name="input_permission_sets"></a> [permission\_sets](#input\_permission\_sets) | Map of permission set name to settings. session\_duration is an ISO 8601 hour duration (PT1H to PT12H). Defaults to governance (PT1H), production-admin (PT1H) and development-admin (PT4H); a supplied map replaces the defaults. | <pre>map(object({<br/>    description               = optional(string)<br/>    session_duration          = optional(string, "PT1H")<br/>    managed_policy_arns       = optional(list(string), [])<br/>    inline_policy             = optional(string)<br/>    customer_managed_policies = optional(list(object({ name = string, path = optional(string, "/") })), [])<br/>  }))</pre> | <pre>{<br/>  "development-admin": {<br/>    "description": "Administrator access to development",<br/>    "managed_policy_arns": [<br/>      "arn:aws:iam::aws:policy/AdministratorAccess"<br/>    ],<br/>    "session_duration": "PT4H"<br/>  },<br/>  "governance": {<br/>    "description": "Organization governance, billing and audit read access",<br/>    "managed_policy_arns": [<br/>      "arn:aws:iam::aws:policy/AWSOrganizationsFullAccess",<br/>      "arn:aws:iam::aws:policy/job-function/Billing",<br/>      "arn:aws:iam::aws:policy/AWSCloudTrail_ReadOnlyAccess"<br/>    ],<br/>    "session_duration": "PT1H"<br/>  },<br/>  "production-admin": {<br/>    "description": "Administrator access to production",<br/>    "managed_policy_arns": [<br/>      "arn:aws:iam::aws:policy/AdministratorAccess"<br/>    ],<br/>    "session_duration": "PT1H"<br/>  }<br/>}</pre> | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to permission sets. | `map(string)` | `{}` | no |
| <a name="input_users"></a> [users](#input\_users) | Map of key to user, created in builtin mode only. There are no default users. Must be empty when identity\_source is external. | <pre>map(object({<br/>    user_name    = string<br/>    display_name = string<br/>    given_name   = string<br/>    family_name  = string<br/>    email        = string<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_group_ids"></a> [group\_ids](#output\_group\_ids) | Map of groups key to identity store group ID (created in builtin mode, looked up by display name in external mode). |
| <a name="output_identity_store_id"></a> [identity\_store\_id](#output\_identity\_store\_id) | ID of the identity store attached to the instance. Null when create is false. |
| <a name="output_instance_arn"></a> [instance\_arn](#output\_instance\_arn) | ARN of the IAM Identity Center instance read from aws\_ssoadmin\_instances. Null when create is false. |
| <a name="output_permission_set_arns"></a> [permission\_set\_arns](#output\_permission\_set\_arns) | Map of permission set name to permission set ARN. |
<!-- END_TF_DOCS -->