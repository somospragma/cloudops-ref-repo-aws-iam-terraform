###########################################
########### Local Variables ###############
###########################################

# Patrón PC-IAC-012: Transformaciones de datos complejas en locals.tf
# Flatten de policies: genera una entrada por cada policy dentro de cada role
# para evitar el límite de 6144 caracteres de AWS IAM Policy.

locals {
  policy_flat = flatten([
    for role_key, role in var.iam_config : [
      for idx, policy in role.policies : {
        key           = "${role_key}-${idx}"
        role_key      = role_key
        policy_idx    = idx
        description   = policy.policy_description
        statements    = policy.policy_statements
        tags          = role.additional_tags
        service       = role.service
        application   = role.application
        functionality = role.functionality
      } if length(policy.policy_statements) > 0
    ]
  ])

  policy_map = { for p in local.policy_flat : p.key => p }

  # Nombre físico del rol: name_override si se define; si no, la convención del módulo.
  role_names = {
    for role_key, role in var.iam_config : role_key => coalesce(
      role.name_override,
      join("-", [var.client, var.project, var.environment, "role", role.service, role.application, role.functionality])
    )
  }
}
