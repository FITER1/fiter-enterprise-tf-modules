variable "create" {
  description = "Master toggle. When false the module plans no resources or data sources and outputs are null or empty."
  type        = bool
  default     = true
}

variable "expected_region" {
  description = "Region the Identity Center instance was enabled in. When set, the plan fails if the provider region differs. Null skips the check."
  type        = string
  default     = null
}

variable "identity_source" {
  description = "`builtin` manages groups, users and memberships in the Identity Center identity store. `external` plans none of them and looks groups up by display name (the identity provider SCIM sync must have created them)."
  type        = string
  default     = "builtin"

  validation {
    condition     = contains(["builtin", "external"], var.identity_source)
    error_message = "identity_source must be either \"builtin\" or \"external\"."
  }
}

variable "groups" {
  description = "Map of key to group. In builtin mode the groups are created; in external mode each display_name is looked up and must already exist."
  type = map(object({
    display_name = string
    description  = optional(string)
  }))
  default = {}
}

variable "users" {
  description = "Map of key to user, created in builtin mode only. There are no default users. Must be empty when identity_source is external."
  type = map(object({
    user_name    = string
    display_name = string
    given_name   = string
    family_name  = string
    email        = string
  }))
  default = {}

  validation {
    condition     = var.identity_source == "builtin" || length(var.users) == 0
    error_message = "users must be empty when identity_source is \"external\"; users come from the identity provider."
  }
}

variable "group_memberships" {
  description = "List of user and group keys (keys of users and groups) to add as group memberships. Builtin mode only."
  type = list(object({
    user  = string
    group = string
  }))
  default = []

  validation {
    condition     = var.identity_source == "builtin" || length(var.group_memberships) == 0
    error_message = "group_memberships must be empty when identity_source is \"external\"."
  }

  validation {
    condition     = alltrue([for m in var.group_memberships : contains(keys(var.users), m.user) && contains(keys(var.groups), m.group)])
    error_message = "Every group_memberships entry must reference existing keys of users and groups."
  }
}

variable "permission_sets" {
  description = "Map of permission set name to settings. session_duration is an ISO 8601 hour duration (PT1H to PT12H). Defaults to governance (PT1H), production-admin (PT1H) and development-admin (PT4H); a supplied map replaces the defaults."
  type = map(object({
    description               = optional(string)
    session_duration          = optional(string, "PT1H")
    managed_policy_arns       = optional(list(string), [])
    inline_policy             = optional(string)
    customer_managed_policies = optional(list(object({ name = string, path = optional(string, "/") })), [])
  }))
  default = {
    governance = {
      description      = "Organization governance, billing and audit read access"
      session_duration = "PT1H"
      managed_policy_arns = [
        "arn:aws:iam::aws:policy/AWSOrganizationsFullAccess",
        "arn:aws:iam::aws:policy/job-function/Billing",
        "arn:aws:iam::aws:policy/AWSCloudTrail_ReadOnlyAccess",
      ]
    }
    production-admin = {
      description         = "Administrator access to production"
      session_duration    = "PT1H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"]
    }
    development-admin = {
      description         = "Administrator access to development"
      session_duration    = "PT4H"
      managed_policy_arns = ["arn:aws:iam::aws:policy/AdministratorAccess"]
    }
  }

  validation {
    condition     = alltrue([for ps in values(var.permission_sets) : can(regex("^PT(1[0-2]|[1-9])H$", ps.session_duration))])
    error_message = "session_duration must be an ISO 8601 duration between PT1H and PT12H."
  }
}

variable "account_assignments" {
  description = "List of assignments of a group (key of groups) to a permission set (key of permission_sets) in an AWS account. Empty by default. Avoid assigning workload access to the management account."
  type = list(object({
    group          = string
    permission_set = string
    account_id     = string
  }))
  default = []

  validation {
    condition     = alltrue([for a in var.account_assignments : contains(keys(var.groups), a.group)])
    error_message = "Every account_assignments group must be a key of groups."
  }

  validation {
    condition     = alltrue([for a in var.account_assignments : contains(keys(var.permission_sets), a.permission_set)])
    error_message = "Every account_assignments permission_set must be a key of permission_sets."
  }

  validation {
    condition     = alltrue([for a in var.account_assignments : can(regex("^[0-9]{12}$", a.account_id))])
    error_message = "Every account_assignments account_id must be a 12 digit AWS account ID."
  }
}

variable "tags" {
  description = "Tags applied to permission sets."
  type        = map(string)
  default     = {}
}
