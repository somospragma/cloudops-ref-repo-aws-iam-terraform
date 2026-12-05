###########################################
########## Common variables ###############
###########################################

variable "environment" {
  type        = string
  description = "Environment where resources will be deployed"
}

variable "client" {
  type        = string
  description = "Client name"
}

variable "project" {
  type        = string
  description = "Project name"
}

###########################################
############# IAM variables ###############
###########################################

variable "iam_config" {
  type = map(object({
    functionality       = string
    application         = string
    service             = string
    path                = string
    type                = string
    identifiers         = list(string)
    assume_role_actions = optional(list(string), ["sts:AssumeRole"])
    principal_conditions = list(object({
      test     = string
      variable = string
      values   = list(string)
    }))
    policies = list(object({
      policy_description = string
      policy_statements = list(object({
        sid       = string
        actions   = list(string)
        resources = list(string)
        effect    = string
        condition = list(object({
          test     = string
          variable = string
          values   = list(string)
        }))
      }))
    }))
    managed_policy_arns     = optional(list(string), [])
    additional_tags         = optional(map(string), {})
    name_override           = optional(string)
    description             = optional(string)
    max_session_duration    = optional(number)
    inline_policies         = optional(map(string), {})
    assume_role_policy_json = optional(string)
  }))
  description = <<EOF
    Map of IAM roles to create. The key is a unique identifier for the role.
    
    - functionality: (string) Functionality name.
    - application: (string) Application name.
    - service: (string) Service name. 
    - path: (string) Path to the role.
    - type: (string) Type of principal. Valid values include AWS, Service, Federated, CanonicalUser and *.
    - identifiers: (list(string)) List of identifiers for principals. When type is AWS, these are IAM principal ARNs, e.g., arn:aws:iam::12345678901:role/yak-role. When type is Service, these are AWS Service roles, e.g., lambda.amazonaws.com. When type is Federated, these are web identity users or SAML provider ARNs, e.g., accounts.google.com or arn:aws:iam::12345678901:saml-provider/yak-saml-provider.
    - assume_role_actions: (optional(list(string))) List of actions for the assume role policy. Defaults to ["sts:AssumeRole"]. For EKS Auto Mode, use ["sts:AssumeRole", "sts:TagSession"].
    - principal_conditions: (list(object))
        - test: (string) Name of the IAM condition operator to evaluate.
        - values: (list(string)) Values to evaluate the condition against. If multiple values are provided, the condition matches if at least one of them applies. That is, AWS evaluates multiple values as though using an "OR" boolean operation.
        - variable: (string) Name of a Context Variable to apply the condition to. Context variables may either be standard AWS variables starting with aws: or service-specific variables prefixed with the service name.
    - policies: (list(object))
      - policy_description: (string) Policy description.
      - policy_statements: (list(object))
        - sid: (string) Sid (statement ID) is an identifier for a policy statement.
        - actions: (list(string)) List of actions that this statement either allows or denies
        - resources: (list(string)) List of resource ARNs that this statement applies to. This is required by AWS if used for an IAM policy. Conflicts with not_resources.
        - effect: (string) Whether this statement allows or denies the given actions. Valid values are Allow and Deny. Defaults to Allow.
        - condition: (list(object))
          - test: (string) Name of the IAM condition operator to evaluate.
          - variable: (string) Name of a Context Variable to apply the condition to. Context variables may either be standard AWS variables starting with aws: or service-specific variables prefixed with the service name.
          - values: (list(string)) Values to evaluate the condition against. If multiple values are provided, the condition matches if at least one of them applies. That is, AWS evaluates multiple values as though using an "OR" boolean operation.
    - managed_policy_arns: (optional(list(string))) List of AWS managed policy ARNs to attach to the IAM role. For example: ["arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"]. Defaults to an empty list if not specified.
    - additional_tags: (optional(map(string))) Additional tags specific to this IAM role. Defaults to an empty map if not specified.
    - name_override: (optional(string)) Exact physical name of the IAM role. If null (default), the name is built as <client>-<project>-<environment>-role-<service>-<application>-<functionality>.
    - description: (optional(string)) Description of the IAM role. Defaults to null (no description is set).
    - max_session_duration: (optional(number)) Maximum session duration in seconds (3600 to 43200). Defaults to null (provider default, 3600). Must be a whole number.
    - inline_policies: (optional(map(string))) Inline policies to embed in the role (aws_iam_role_policy). The key is the policy name (1 to 128 characters of [A-Za-z0-9_+=,.@-], no slash) and the value is the policy document as a JSON string with a Statement key. Defaults to an empty map. Meant to adopt existing roles that already carry inline policies; prefer `policies` (managed policies) for new roles. Inline policies are not exclusive: those the role already has and are not listed here are not managed (nor deleted) by the module, but removing an entry from this map deletes that policy from the role in AWS.
    - assume_role_policy_json: (optional(string)) Complete trust policy document as a JSON string with a Statement key. If set, it replaces the one generated from type, identifiers, assume_role_actions and principal_conditions. `type` is still required by the object type and is ignored; `identifiers` and `principal_conditions` must be empty lists and `assume_role_actions` must be left undefined, otherwise the validation fails (so a field written by the consumer is never silently dropped). The module no longer guarantees the trust policy of that role: its security review is up to the consumer. Defaults to null.
  EOF

  validation {
    condition = alltrue([
      for key, config in var.iam_config :
      length(config.functionality) > 0 && length(config.application) > 0 && length(config.service) > 0
    ])
    error_message = "Los campos functionality, application y service son obligatorios y no pueden estar vacíos."
  }

  validation {
    condition = alltrue([
      for key, config in var.iam_config :
      contains(["AWS", "Service", "Federated", "CanonicalUser", "*"], config.type)
    ])
    error_message = "El tipo de principal debe ser uno de: AWS, Service, Federated, CanonicalUser, *."
  }

  validation {
    condition = alltrue([
      for key, config in var.iam_config :
      config.max_session_duration == null ? true : (config.max_session_duration >= 3600 && config.max_session_duration <= 43200 && floor(config.max_session_duration) == config.max_session_duration)
    ])
    error_message = "max_session_duration debe ser un número entero entre 3600 y 43200 segundos."
  }

  validation {
    condition = alltrue([
      for key, config in var.iam_config :
      config.assume_role_policy_json == null ? true : can(jsondecode(config.assume_role_policy_json).Statement)
    ])
    error_message = "assume_role_policy_json debe ser un documento JSON de política con la clave Statement."
  }

  validation {
    condition = alltrue([
      for key, config in var.iam_config :
      config.assume_role_policy_json == null ? true : (
        (config.principal_conditions == null ? true : length(config.principal_conditions) == 0) &&
        (config.identifiers == null ? true : length(config.identifiers) == 0)
      )
    ])
    error_message = "Con assume_role_policy_json, principal_conditions e identifiers deben ser listas vacías: el trust policy se toma completo del JSON y esos campos no se aplicarían."
  }

  validation {
    condition = alltrue([
      for key, config in var.iam_config :
      config.assume_role_policy_json == null ? true : (config.assume_role_actions == null ? true : toset(config.assume_role_actions) == toset(["sts:AssumeRole"]))
    ])
    error_message = "Con assume_role_policy_json, assume_role_actions no se aplica: dejalo sin definir (las acciones se toman del JSON)."
  }

  validation {
    condition = alltrue(flatten([
      for key, config in var.iam_config : [
        for name, doc in config.inline_policies : can(regex("^[\\w+=,.@-]{1,128}$", name)) && can(jsondecode(doc).Statement)
      ]
    ]))
    error_message = "Cada inline policy debe tener un nombre válido para IAM ([A-Za-z0-9_+=,.@-], 1 a 128 caracteres, sin barra) y un documento JSON con la clave Statement."
  }
}
