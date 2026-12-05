###########################################
########### IAM Resources #################
###########################################

resource "aws_iam_role" "iam_role" {
  provider = aws.project
  for_each = var.iam_config

  name                 = local.role_names[each.key]
  description          = each.value.description
  path                 = each.value.path
  max_session_duration = each.value.max_session_duration
  assume_role_policy   = each.value.assume_role_policy_json != null ? each.value.assume_role_policy_json : data.aws_iam_policy_document.assume_role[each.key].json

  tags = merge(
    {
      Name           = local.role_names[each.key]
      application_id = each.value.application
    },
    each.value.additional_tags
  )
}

data "aws_iam_policy_document" "assume_role" {
  provider = aws.project
  for_each = var.iam_config

  statement {
    actions = each.value.assume_role_actions
    principals {
      type        = each.value.type
      identifiers = each.value.identifiers
    }

    dynamic "condition" {
      for_each = each.value.principal_conditions
      content {
        test     = condition.value.test
        variable = condition.value.variable
        values   = condition.value.values
      }
    }
  }
}

###########################################
######## Custom Policies (per policy) #####
###########################################

data "aws_iam_policy_document" "dynamic_policy" {
  provider = aws.project
  for_each = local.policy_map

  dynamic "statement" {
    for_each = each.value.statements
    content {
      sid       = statement.value.sid
      actions   = statement.value.actions
      resources = statement.value.resources
      effect    = statement.value.effect

      dynamic "condition" {
        for_each = statement.value.condition
        content {
          test     = condition.value.test
          variable = condition.value.variable
          values   = condition.value.values
        }
      }
    }
  }
}

resource "aws_iam_policy" "policy" {
  provider = aws.project
  for_each = local.policy_map

  name        = join("-", [var.client, var.project, var.environment, "policy", each.value.service, each.value.application, each.value.functionality, each.value.policy_idx])
  description = each.value.description
  policy      = data.aws_iam_policy_document.dynamic_policy[each.key].json

  tags = merge(
    {
      Name = join("-", [var.client, var.project, var.environment, "policy", each.value.service, each.value.application, each.value.functionality, each.value.policy_idx])
    },
    each.value.tags
  )
}

resource "aws_iam_role_policy_attachment" "attachment" {
  provider = aws.project
  for_each = local.policy_map

  role       = aws_iam_role.iam_role[each.value.role_key].name
  policy_arn = aws_iam_policy.policy[each.key].arn
}

###########################################
######## AWS Managed Policies #############
###########################################

resource "aws_iam_role_policy_attachment" "managed_policy_attachment" {
  provider = aws.project
  for_each = {
    for item in flatten([
      for role_key, role in var.iam_config : [
        for arn in role.managed_policy_arns : {
          role_key   = role_key
          policy_arn = arn
        }
      ]
    ]) : "${item.role_key}-${replace(item.policy_arn, "/[/:]/", "-")}" => item
  }

  role       = aws_iam_role.iam_role[each.value.role_key].name
  policy_arn = each.value.policy_arn
}

###########################################
############ Inline Policies ##############
###########################################

resource "aws_iam_role_policy" "inline" {
  provider = aws.project
  for_each = local.inline_policy_map

  name   = each.value.policy_name
  role   = aws_iam_role.iam_role[each.value.role_key].name
  policy = each.value.policy_json
}
