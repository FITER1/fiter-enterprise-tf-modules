<!-- BEGIN_TF_DOCS -->
# Organization Module

Creates or references an AWS Organization for the landing zone. Run it in the management account.

## Modes

- `create`: manages the organization (all features, `SERVICE_CONTROL_POLICY` enabled, trusted access for cloudtrail, guardduty, securityhub, config, sso and access-analyzer plus `extra_service_access_principals`), the Workloads OU and the member accounts in `member_accounts`.
- `reference`: manages no `aws_organizations_*` resources. Reads the organization and the Workloads OU through data sources and takes account IDs from `account_ids`.

Outputs have the same shape in both modes. `create = false` plans nothing.

## Reference mode prerequisites

Reference mode cannot enable anything. The existing organization must already have:

- all features enabled
- the `SERVICE_CONTROL_POLICY` policy type enabled on the root
- trusted service access for every principal in `service_access_principals` and `extra_service_access_principals`
- an OU named `workloads_ou_name` directly under the root (or under `workloads_ou_parent_id`)

A missing principal or policy type, or an `account_ids` value that is not an account in the organization, fails the plan with a postcondition on the organization data source.

## Account removal

Member accounts are created with `close_on_deletion = false` and `prevent_destroy`. Removing an entry from `member_accounts` fails the plan; drop the account from state (`terraform state rm`) and remove it from the organization out of band. The account is not closed and stays billable until it is closed manually.

`role_name`, `iam_user_access_to_billing` and `email` are ignored after creation.

The organization, OU and accounts have `prevent_destroy`: moving a managed org to reference mode, or to `create = false`, needs `terraform state rm` first.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 6.0 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
# Create a new organization with a Workloads OU and two member accounts, and reference an existing one.

provider "aws" {
  region = "us-east-1"
}

module "organization" {
  source = "../"

  mode = "create"

  member_accounts = {
    production = {
      name  = "example-production"
      email = "aws-production@example.com"
    }
    development = {
      name  = "example-development"
      email = "aws-development@example.com"
    }
  }

  tags = {
    Environment = "management"
  }
}

module "existing_organization" {
  source = "../"

  mode = "reference"

  workloads_ou_name = "Workloads"

  account_ids = {
    production  = "111111111111"
    development = "222222222222"
  }
}
```

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_organizations_account.member](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_account) | resource |
| [aws_organizations_organization.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_organization) | resource |
| [aws_organizations_organizational_unit.workloads](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_organizational_unit) | resource |
| [aws_organizations_organization.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/organizations_organization) | data source |
| [aws_organizations_organizational_unit.workloads](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/organizations_organizational_unit) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_account_ids"></a> [account\_ids](#input\_account\_ids) | Existing member account IDs keyed by the same identifiers as `member_accounts` (reference mode). Ignored in create mode. | `map(string)` | `{}` | no |
| <a name="input_create"></a> [create](#input\_create) | Master toggle. When false the module plans no resources and outputs are null or empty. | `bool` | `true` | no |
| <a name="input_extra_enabled_policy_types"></a> [extra\_enabled\_policy\_types](#input\_extra\_enabled\_policy\_types) | Additional policy types enabled on the root (create mode) besides `SERVICE_CONTROL_POLICY`. | `list(string)` | `[]` | no |
| <a name="input_extra_service_access_principals"></a> [extra\_service\_access\_principals](#input\_extra\_service\_access\_principals) | Additional service principals appended to `service_access_principals`. | `list(string)` | `[]` | no |
| <a name="input_member_accounts"></a> [member\_accounts](#input\_member\_accounts) | Member accounts to create (create mode), keyed by a stable identifier. `parent_id` overrides the Workloads OU as the parent. | <pre>map(object({<br/>    name      = string<br/>    email     = string<br/>    parent_id = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_mode"></a> [mode](#input\_mode) | `create` manages the organization, Workloads OU and member accounts. `reference` only reads an existing organization and OU. | `string` | `"create"` | no |
| <a name="input_service_access_principals"></a> [service\_access\_principals](#input\_service\_access\_principals) | Service principals granted trusted access to the organization (create mode) or required to already have it (reference mode). | `list(string)` | <pre>[<br/>  "cloudtrail.amazonaws.com",<br/>  "guardduty.amazonaws.com",<br/>  "securityhub.amazonaws.com",<br/>  "config.amazonaws.com",<br/>  "sso.amazonaws.com",<br/>  "access-analyzer.amazonaws.com"<br/>]</pre> | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to the OU and member accounts. | `map(string)` | `{}` | no |
| <a name="input_workloads_ou_name"></a> [workloads\_ou\_name](#input\_workloads\_ou\_name) | Name of the Workloads OU. Created in create mode, looked up in reference mode. | `string` | `"Workloads"` | no |
| <a name="input_workloads_ou_parent_id"></a> [workloads\_ou\_parent\_id](#input\_workloads\_ou\_parent\_id) | Parent ID used to look up the Workloads OU in reference mode. Defaults to the organization root. | `string` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_account_ids"></a> [account\_ids](#output\_account\_ids) | Member account IDs keyed by `member_accounts` key (create mode) or the `account_ids` input (reference mode). |
| <a name="output_management_account_id"></a> [management\_account\_id](#output\_management\_account\_id) | Management account ID. Null when create is false. |
| <a name="output_organization_id"></a> [organization\_id](#output\_organization\_id) | Organization ID. Null when create is false. |
| <a name="output_root_id"></a> [root\_id](#output\_root\_id) | Organization root ID. Null when create is false. |
| <a name="output_workloads_ou_id"></a> [workloads\_ou\_id](#output\_workloads\_ou\_id) | Workloads OU ID. Null when create is false. |
<!-- END_TF_DOCS -->