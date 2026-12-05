# Funcionalidad nueva (v1.1.0): name_override, description y max_session_duration.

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
      description          = "Rol adoptado"
      max_session_duration = 7200
    }
    "plain" = {
      functionality        = "signer"
      application          = "app"
      service              = "iam"
      path                 = "/"
      type                 = "Service"
      identifiers          = ["lambda.amazonaws.com"]
      principal_conditions = []
      policies             = []
    }
  }
}

run "name_override_and_role_attributes" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = aws_iam_role.iam_role["adopted"].name == "legacy-exact-role-name"
    error_message = "name_override no se aplicó"
  }

  assert {
    condition     = aws_iam_role.iam_role["adopted"].tags["Name"] == "legacy-exact-role-name"
    error_message = "El tag Name debe reflejar el nombre efectivo"
  }

  assert {
    condition     = aws_iam_role.iam_role["plain"].name == "acme-demo-dev-role-iam-app-signer"
    error_message = "Sin name_override el nombre debe seguir la convención"
  }

  assert {
    condition     = aws_iam_role.iam_role["adopted"].description == "Rol adoptado" && aws_iam_role.iam_role["adopted"].max_session_duration == 7200
    error_message = "description/max_session_duration no se aplicaron"
  }
}

run "invalid_max_session_duration" {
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
        max_session_duration = 100
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "fractional_max_session_duration" {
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
        max_session_duration = 3600.5
      }
    }
  }

  expect_failures = [var.iam_config]
}

run "max_session_duration_bounds_accepted" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "min" = {
        functionality        = "x"
        application          = "y"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        max_session_duration = 3600
      }
      "max" = {
        functionality        = "x"
        application          = "z"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        max_session_duration = 43200
      }
    }
  }

  assert {
    condition     = aws_iam_role.iam_role["min"].max_session_duration == 3600 && aws_iam_role.iam_role["max"].max_session_duration == 43200
    error_message = "Los límites 3600 y 43200 deben aceptarse"
  }
}

run "null_and_empty_override_use_convention" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  variables {
    iam_config = {
      "explicit-null" = {
        functionality        = "x"
        application          = "y"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        name_override        = null
        description          = null
        max_session_duration = null
      }
      "empty-string" = {
        functionality        = "x"
        application          = "z"
        service              = "lambda"
        path                 = "/"
        type                 = "Service"
        identifiers          = ["lambda.amazonaws.com"]
        principal_conditions = []
        policies             = []
        name_override        = ""
      }
    }
  }

  assert {
    condition     = aws_iam_role.iam_role["explicit-null"].name == "acme-demo-dev-role-lambda-y-x" && aws_iam_role.iam_role["empty-string"].name == "acme-demo-dev-role-lambda-z-x"
    error_message = "null y cadena vacía en name_override deben usar la convención del módulo"
  }

  assert {
    condition     = aws_iam_role.iam_role["explicit-null"].description == null && aws_iam_role.iam_role["explicit-null"].max_session_duration == null
    error_message = "description y max_session_duration en null deben equivaler a omitirlos"
  }
}
