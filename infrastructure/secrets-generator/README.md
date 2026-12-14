<!-- BEGIN_TF_DOCS -->
# Secrets Generator Module
This Terraform module is responsible for generating secrets for the infrastructure.
It is designed to be reusable and can be integrated into various parts of the infrastructure
to ensure that secrets are consistently and securely generated.

The module will output the generated secrets which can be used in other parts of your infrastructure.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.5 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |
| <a name="requirement_random"></a> [random](#requirement\_random) | >= 3.7 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 6.0 |
| <a name="provider_random"></a> [random](#provider\_random) | >= 3.7 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
# Generates random secrets and stores them in AWS Secrets Manager.
# Secret ARNs are scoped to the cluster name prefix.

module "secrets" {
  source      = "../"
  clustername = "example-customer-dev" # change to your EKS cluster name
  path_prefix = null                   # optional; defaults to kubernetes/<clustername>, e.g. "ecs/example-customer-dev"

  secret_reader_arns = [
    "arn:aws:iam::123456789012:role/example-customer-dev-external-secrets", # change to your External Secrets operator role ARN
  ]

  secrets = {
    grafana = {
      passwordLength       = 24
      overridesSpecialChar = "!#$%&*()-_=+[]{}<>:?" # special chars to include; omit to use the default set
    }
    app_secret = {} # uses default length (32) and default special chars
    admin_password = {
      policy         = "strong" # upper+lower+digit+special, no adjacent repeats; ignores overridesSpecialChar
      passwordLength = 24       # 12-50 for strong
      generation     = 1        # bump to regenerate
    }
  }

  common_tags = {
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}
```

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_secrets_manager"></a> [secrets\_manager](#module\_secrets\_manager) | terraform-aws-modules/secrets-manager/aws | ~> 2.0 |

## Resources

| Name | Type |
|------|------|
| [random_string.strong_lower_special](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |
| [random_string.strong_upper_digit](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_clustername"></a> [clustername](#input\_clustername) | Name of Kubernetes Cluster | `string` | n/a | yes |
| <a name="input_common_tags"></a> [common\_tags](#input\_common\_tags) | Common tags to be applied to all resources | `map(any)` | `{}` | no |
| <a name="input_path_prefix"></a> [path\_prefix](#input\_path\_prefix) | Secret name prefix, without leading or trailing slash. Defaults to kubernetes/<clustername> when null. | `string` | `null` | no |
| <a name="input_secret_reader_arns"></a> [secret\_reader\_arns](#input\_secret\_reader\_arns) | List of ARNs that can read the secrets | `list(string)` | `[]` | no |
| <a name="input_secrets"></a> [secrets](#input\_secrets) | Secrets to be generated. policy "strong" generates a password with at least one upper, lower, digit and special character and no two identical adjacent characters (Fineract strong policy); it requires 12 <= passwordLength <= 50, ignores overridesSpecialChar, and generation (bump to regenerate) applies only to it. | <pre>map(object({<br/>    passwordLength       = optional(number, 32)<br/>    overridesSpecialChar = optional(string, "!#$%&*()-_=+[]{}<>:?")<br/>    policy               = optional(string, "random")<br/>    generation           = optional(number, 1)<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_secret"></a> [secret](#output\_secret) | Name of Generated Secret |
| <a name="output_secret_arn"></a> [secret\_arn](#output\_secret\_arn) | ARN of Generated Secret |
<!-- END_TF_DOCS -->