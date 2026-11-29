<!-- BEGIN_TF_DOCS -->
# SCP Module

Creates service control policies and attaches them to organization targets (typically the Workloads OU). Run it in the management account with the `SERVICE_CONTROL_POLICY` policy type enabled on the root (the `organization` module does this).

## Built-in policies

| Toggle | Default | Effect |
|---|---|---|
| `deny_leave_organization` | `true` | Denies `organizations:LeaveOrganization`. |
| `protect_security_services` | `true` | Denies stopping or deleting CloudTrail trails, GuardDuty detectors and members, Security Hub and its standards, AWS Config recorders and delivery channels, and IAM Access Analyzer analyzers. `config:Put*` is not denied so the recorder can still be created. |
| `region_allowlist` | `false` | Denies everything except global services outside `allowed_regions`. `allowed_regions` is required when enabled. |
| `deny_root_actions` | `true` | Denies every action to the root user of member accounts. |

`exempt_principal_arns` (default `OrganizationAccountAccessRole`) is applied as an `ArnNotLike` condition on `aws:PrincipalArn` to the first three built-ins. It is never applied to `deny_root_actions`. Add your security and deployment automation roles to it: `protect_security_services` also denies in-place updates (for example `guardduty:UpdateDetector`, `cloudtrail:UpdateTrail`), so any role that changes or destroys the security baseline must be exempt.

`deny_root_actions` has no exemption. Recovery that needs member-account root means detaching or disabling the policy from the management account first. Test centralized root access (`sts:AssumeRoot`) against it in Development before relying on it.

`custom_policies` adds further policies keyed by name. Every policy is attached to every ID in `target_ids`. Each policy document must be at most 5120 characters; the module fails the plan otherwise.

The region list follows the AWS example "Deny access to AWS based on the requested AWS Region" (https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps_examples_general.html), extended with `account:*`, `access-analyzer:*` and `sso:*`. Review it against the services you use.

## Limitations

- SCPs grant no permissions. They only limit what IAM policies can allow.
- SCPs do not apply to the management account.
- Service-linked roles are not restricted by SCPs.
- SCPs do not replace IAM policies, S3 Block Public Access, resource policies or network controls.

Test every change in the Development account before attaching it to Production, and check emergency access and service-managed operations first. A region allowlist in particular can break services that call other Regions.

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
# Attach the built-in SCPs, a Region allowlist and one custom policy to the Workloads OU.

provider "aws" {
  region = "us-east-1"
}

module "scp" {
  source = "../"

  target_ids = ["ou-ab12-cdef3456"]

  exempt_principal_arns = [
    "arn:aws:iam::*:role/OrganizationAccountAccessRole",
    "arn:aws:iam::*:role/security-automation",
  ]

  region_allowlist = true
  allowed_regions  = ["eu-west-1", "us-east-1"]

  custom_policies = {
    deny-iam-users = {
      description = "Deny creation of IAM users."
      content = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect   = "Deny"
          Action   = ["iam:CreateUser"]
          Resource = "*"
        }]
      })
    }
  }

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
| [aws_organizations_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_policy) | resource |
| [aws_organizations_policy_attachment.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_policy_attachment) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_allowed_regions"></a> [allowed\_regions](#input\_allowed\_regions) | Regions permitted when region\_allowlist is true. Must be non-empty in that case. | `list(string)` | `[]` | no |
| <a name="input_create"></a> [create](#input\_create) | Master toggle. When false the module plans no resources and outputs are empty. | `bool` | `true` | no |
| <a name="input_custom_policies"></a> [custom\_policies](#input\_custom\_policies) | Additional SCPs keyed by name. content is a JSON policy document of at most 5120 characters. | <pre>map(object({<br/>    description = string<br/>    content     = string<br/>  }))</pre> | `{}` | no |
| <a name="input_deny_leave_organization"></a> [deny\_leave\_organization](#input\_deny\_leave\_organization) | Create the policy denying organizations:LeaveOrganization. | `bool` | `true` | no |
| <a name="input_deny_root_actions"></a> [deny\_root\_actions](#input\_deny\_root\_actions) | Create the policy denying every action to the root user of member accounts. Root is never exempted by exempt\_principal\_arns. | `bool` | `true` | no |
| <a name="input_exempt_principal_arns"></a> [exempt\_principal\_arns](#input\_exempt\_principal\_arns) | Principal ARN patterns exempted from the leave-organization, security-service and region built-ins through an ArnNotLike condition on aws:PrincipalArn. Never applied to deny\_root\_actions. An empty list removes the condition. | `list(string)` | <pre>[<br/>  "arn:aws:iam::*:role/OrganizationAccountAccessRole"<br/>]</pre> | no |
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | Prefix added to every policy name. | `string` | `""` | no |
| <a name="input_protect_security_services"></a> [protect\_security\_services](#input\_protect\_security\_services) | Create the policy denying destructive actions on CloudTrail, GuardDuty, Security Hub, AWS Config and IAM Access Analyzer. | `bool` | `true` | no |
| <a name="input_region_allowlist"></a> [region\_allowlist](#input\_region\_allowlist) | Create the policy denying every action outside allowed\_regions except the global services in the NotAction list. | `bool` | `false` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to every policy. | `map(string)` | `{}` | no |
| <a name="input_target_ids"></a> [target\_ids](#input\_target\_ids) | Organization root, OU or account IDs every policy is attached to. Typically the Workloads OU ID. Order matters: reordering re-keys the attachments. | `list(string)` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_attachment_count"></a> [attachment\_count](#output\_attachment\_count) | Number of policy attachments (policies times targets). |
| <a name="output_policy_arns"></a> [policy\_arns](#output\_policy\_arns) | Map of policy name to policy ARN. Empty when create is false. |
| <a name="output_policy_ids"></a> [policy\_ids](#output\_policy\_ids) | Map of policy name to policy ID. Empty when create is false. |
<!-- END_TF_DOCS -->