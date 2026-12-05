# Funcionalidad nueva (v1.2.0): inline_policies y assume_role_policy_json, con sus guardas.

mock_provider "aws" {
  alias = "project"

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  client      = "acme"
  project     = "demo"
  environment = "dev"

  iam_config = {
    "adopted" = {
      functionality        = "x"
      application          = "y"
      service              = "lambda"
      path                 = "/"
      type                 = "Service"
      identifiers          = ["lambda.amazonaws.com"]
      principal_conditions = []
      policies             = []
      name_override        = "legacy-exact-role-name"
      inline_policies = {
        "logs"  = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"logs:*\",\"Resource\":\"*\"}]}"
        "other" = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
      }
    }
    "custom-trust" = {
      functionality           = "signer"
      application             = "app"
      service                 = "iam"
      path                    = "/"
      type                    = "Service"
      identifiers             = []
      principal_conditions    = []
      policies                = []
      assume_role_policy_json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"AWS\":\"arn:aws:iam::123456789012:root\"},\"Action\":\"sts:AssumeRole\",\"Condition\":{\"StringEquals\":{\"sts:ExternalId\":\"abc\"}}}]}"
    }
  }
}

run "inline_policies" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = toset(keys(aws_iam_role_policy.inline)) == toset(["adopted/logs", "adopted/other"])
    error_message = "Claves de inline policies inesperadas"
  }

  assert {
    condition     = aws_iam_role_policy.inline["adopted/logs"].name == "logs"
    error_message = "El nombre de la inline policy debe ser la clave del mapa"
  }

  assert {
    condition     = aws_iam_role_policy.inline["adopted/logs"].policy == var.iam_config["adopted"].inline_policies["logs"]
    error_message = "El documento de la inline policy debe ser el JSON provisto"
  }

  assert {
    condition     = aws_iam_role_policy.inline["adopted/logs"].role == "legacy-exact-role-name"
    error_message = "La inline policy debe colgar del rol con su nombre efectivo"
  }

  assert {
    condition     = length(aws_iam_policy.policy) == 0 && length(aws_iam_role_policy_attachment.attachment) == 0
    error_message = "Las inline policies no deben crear policies gestionadas"
  }
}

run "assume_role_policy_json_replaces_generated" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = aws_iam_role.iam_role["custom-trust"].assume_role_policy == var.iam_config["custom-trust"].assume_role_policy_json
    error_message = "assume_role_policy_json debe reemplazar al trust generado"
  }

  assert {
    condition     = aws_iam_role.iam_role["adopted"].assume_role_policy == data.aws_iam_policy_document.assume_role["adopted"].json
    error_message = "Sin assume_role_policy_json se debe usar el trust generado"
  }

  # El data source conserva las claves de v1.0.1 (for_each = var.iam_config), también para roles con JSON propio.
  assert {
    condition     = toset(keys(data.aws_iam_policy_document.assume_role)) == toset(["adopted", "custom-trust"])
    error_message = "El data source assume_role debe iterar sobre todos los roles, como en v1.0.1"
  }

  # Contenido real del trust que arma el módulo para un rol sin JSON propio.
  assert {
    condition     = jsonencode(data.aws_iam_policy_document.assume_role["adopted"].statement) == "[{\"actions\":[\"sts:AssumeRole\"],\"condition\":[],\"effect\":null,\"not_actions\":null,\"not_principals\":[],\"not_resources\":null,\"principals\":[{\"identifiers\":[\"lambda.amazonaws.com\"],\"type\":\"Service\"}],\"resources\":null,\"sid\":null}]"
    error_message = "El trust generado para roles sin assume_role_policy_json cambió"
  }
}

# A1: assume_role_policy_json que se conoce recién en el apply no debe romper el plan del módulo.
run "assume_role_policy_json_unknown_until_apply" {
  command = plan

  module {
    source = "./tests/unknown_trust"
  }

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = toset(output.role_keys) == toset(["late-trust", "regular"])
    error_message = "El plan debe resolver los dos roles aunque assume_role_policy_json sea desconocido"
  }
}

run "trust_json_with_principal_conditions_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality           = "x"
        application             = "y"
        service                 = "lambda"
        path                    = "/"
        type                    = "AWS"
        identifiers             = []
        principal_conditions    = [{ test = "StringEquals", variable = "sts:ExternalId", values = ["secret"] }]
        policies                = []
        assume_role_policy_json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"AWS\":\"arn:aws:iam::123456789012:root\"},\"Action\":\"sts:AssumeRole\"}]}"
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "trust_json_with_identifiers_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality           = "x"
        application             = "y"
        service                 = "lambda"
        path                    = "/"
        type                    = "AWS"
        identifiers             = ["arn:aws:iam::123456789012:root"]
        principal_conditions    = []
        policies                = []
        assume_role_policy_json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"AWS\":\"arn:aws:iam::123456789012:root\"},\"Action\":\"sts:AssumeRole\"}]}"
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "trust_json_with_custom_actions_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality           = "x"
        application             = "y"
        service                 = "lambda"
        path                    = "/"
        type                    = "Federated"
        identifiers             = []
        principal_conditions    = []
        policies                = []
        assume_role_actions     = ["sts:AssumeRoleWithWebIdentity"]
        assume_role_policy_json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"AWS\":\"*\"},\"Action\":\"sts:*\"}]}"
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "trust_json_empty_object_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality           = "x"
        application             = "y"
        service                 = "lambda"
        path                    = "/"
        type                    = "Service"
        identifiers             = []
        principal_conditions    = []
        policies                = []
        assume_role_policy_json = "{}"
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "trust_json_array_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality           = "x"
        application             = "y"
        service                 = "lambda"
        path                    = "/"
        type                    = "Service"
        identifiers             = []
        principal_conditions    = []
        policies                = []
        assume_role_policy_json = "[]"
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "trust_json_invalid_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality           = "x"
        application             = "y"
        service                 = "lambda"
        path                    = "/"
        type                    = "Service"
        identifiers             = []
        principal_conditions    = []
        policies                = []
        assume_role_policy_json = "not json"
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "trust_json_valid_with_empty_lists_accepted" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality           = "x"
        application             = "y"
        service                 = "lambda"
        path                    = "/"
        type                    = "AWS"
        identifiers             = []
        principal_conditions    = []
        policies                = []
        assume_role_policy_json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"AWS\":\"arn:aws:iam::123456789012:root\"},\"Action\":\"sts:AssumeRole\"}]}"
      }
    }
  }

  assert {
    condition     = aws_iam_role.iam_role["r"].assume_role_policy != null
    error_message = "Un trust JSON válido con identifiers y principal_conditions vacíos debe aceptarse"
  }
}

run "inline_policy_name_with_slash_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality        = "x"
        application          = "y"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        inline_policies      = { "b/c" = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "logs:PutLogEvents", Resource = "*" }] }) }
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "inline_policy_key_collision_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "a" = {
        functionality        = "x"
        application          = "y"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        inline_policies      = { "b/c" = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "logs:PutLogEvents", Resource = "*" }] }) }
      }
      "a/b" = {
        functionality        = "x"
        application          = "z"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        inline_policies      = { "c" = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "logs:PutLogEvents", Resource = "*" }] }) }
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "inline_policy_name_too_long_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality        = "x"
        application          = "y"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        inline_policies      = { "ppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppp" = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "logs:PutLogEvents", Resource = "*" }] }) }
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "inline_policy_name_with_space_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality        = "x"
        application          = "y"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        inline_policies      = { "bad name" = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "logs:PutLogEvents", Resource = "*" }] }) }
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "inline_policy_not_json_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality        = "x"
        application          = "y"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        inline_policies      = { "logs" = "not json" }
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "inline_policy_without_statement_rejected" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality        = "x"
        application          = "y"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        inline_policies      = { "logs" = "{}" }
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "inline_policy_name_max_length_and_chars_accepted" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "r" = {
        functionality        = "x"
        application          = "y"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        inline_policies      = { "ppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppppp@" = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "logs:PutLogEvents", Resource = "*" }] }), "A_b+c=d,e.f@g-h" = jsonencode({ Version = "2012-10-17", Statement = [{ Effect = "Allow", Action = "logs:PutLogEvents", Resource = "*" }] }) }
      }
    }
  }

  assert {
    condition     = length(aws_iam_role_policy.inline) == 2
    error_message = "Nombres válidos de IAM (128 caracteres, [A-Za-z0-9_+=,.@-]) deben aceptarse"
  }
}
