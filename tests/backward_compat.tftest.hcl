# Retrocompatibilidad: una configuración que NO usa name_override, description,
# max_session_duration, inline_policies ni assume_role_policy_json debe producir
# exactamente los mismos recursos, claves de for_each y nombres físicos que v1.0.1.
# Los valores esperados están escritos como literales a partir del código de v1.0.1.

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
    "lambda-a" = {
      functionality        = "processor"
      application          = "app01"
      service              = "lambda"
      path                 = "/service-role/"
      type                 = "Service"
      identifiers          = ["lambda.amazonaws.com"]
      principal_conditions = []
      policies = [
        {
          policy_description = "first"
          policy_statements = [
            {
              sid       = "S3"
              actions   = ["s3:GetObject"]
              resources = ["*"]
              effect    = "Allow"
              condition = []
            }
          ]
        },
        {
          policy_description = "second"
          policy_statements = [
            {
              sid       = "SQS"
              actions   = ["sqs:SendMessage"]
              resources = ["*"]
              effect    = "Allow"
              condition = []
            }
          ]
        }
      ]
      managed_policy_arns = ["arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"]
      additional_tags     = { team = "x" }
    }
    "ecs-b" = {
      functionality = "s3"
      application   = "app02"
      service       = "ecs"
      path          = "/"
      type          = "AWS"
      identifiers   = ["arn:aws:iam::123456789012:root"]
      principal_conditions = [
        { test = "StringEquals", variable = "sts:ExternalId", values = ["abc"] }
      ]
      assume_role_actions = ["sts:AssumeRole", "sts:TagSession"]
      policies            = []
    }
  }
}

run "same_resources_names_and_keys" {
  command = plan

  providers = {
    aws.project = aws.project
  }

  assert {
    condition     = toset(keys(aws_iam_role.iam_role)) == toset(["lambda-a", "ecs-b"])
    error_message = "Claves de aws_iam_role distintas a v1.0.1"
  }

  assert {
    condition     = aws_iam_role.iam_role["lambda-a"].name == "acme-demo-dev-role-lambda-app01-processor"
    error_message = "Nombre físico del rol lambda-a distinto a v1.0.1"
  }

  assert {
    condition     = aws_iam_role.iam_role["ecs-b"].name == "acme-demo-dev-role-ecs-app02-s3"
    error_message = "Nombre físico del rol ecs-b distinto a v1.0.1"
  }

  assert {
    condition     = aws_iam_role.iam_role["lambda-a"].tags == tomap({ Name = "acme-demo-dev-role-lambda-app01-processor", application_id = "app01", team = "x" })
    error_message = "Tags del rol distintos a v1.0.1"
  }

  assert {
    condition     = aws_iam_role.iam_role["lambda-a"].path == "/service-role/" && aws_iam_role.iam_role["ecs-b"].path == "/"
    error_message = "path distinto a v1.0.1"
  }

  assert {
    condition     = aws_iam_role.iam_role["lambda-a"].description == null && aws_iam_role.iam_role["lambda-a"].max_session_duration == null
    error_message = "description/max_session_duration deben ser null (no seteados) como en v1.0.1"
  }

  assert {
    condition     = toset(keys(data.aws_iam_policy_document.assume_role)) == toset(["lambda-a", "ecs-b"])
    error_message = "Claves de data assume_role distintas a v1.0.1"
  }

  assert {
    condition     = jsonencode(data.aws_iam_policy_document.assume_role["ecs-b"].statement) == "[{\"actions\":[\"sts:AssumeRole\",\"sts:TagSession\"],\"condition\":[{\"test\":\"StringEquals\",\"values\":[\"abc\"],\"variable\":\"sts:ExternalId\"}],\"effect\":null,\"not_actions\":null,\"not_principals\":[],\"not_resources\":null,\"principals\":[{\"identifiers\":[\"arn:aws:iam::123456789012:root\"],\"type\":\"AWS\"}],\"resources\":null,\"sid\":null}]"
    error_message = "Contenido del trust policy de ecs-b (acciones, principal, condiciones) distinto a v1.0.1"
  }

  assert {
    condition     = jsonencode(data.aws_iam_policy_document.assume_role["lambda-a"].statement) == "[{\"actions\":[\"sts:AssumeRole\"],\"condition\":[],\"effect\":null,\"not_actions\":null,\"not_principals\":[],\"not_resources\":null,\"principals\":[{\"identifiers\":[\"lambda.amazonaws.com\"],\"type\":\"Service\"}],\"resources\":null,\"sid\":null}]"
    error_message = "Contenido del trust policy de lambda-a (acciones, principal, sin condiciones) distinto a v1.0.1"
  }

  assert {
    condition     = length(aws_iam_role_policy.inline) == 0
    error_message = "Sin inline_policies no debe crearse ningún aws_iam_role_policy"
  }

  assert {
    condition     = toset(keys(aws_iam_policy.policy)) == toset(["lambda-a-0", "lambda-a-1"])
    error_message = "Claves de aws_iam_policy distintas a v1.0.1"
  }

  assert {
    condition     = aws_iam_policy.policy["lambda-a-1"].name == "acme-demo-dev-policy-lambda-app01-processor-1"
    error_message = "Nombre físico de la policy distinto a v1.0.1"
  }

  assert {
    condition     = toset(keys(aws_iam_role_policy_attachment.attachment)) == toset(["lambda-a-0", "lambda-a-1"])
    error_message = "Claves de attachment distintas a v1.0.1"
  }

  assert {
    condition     = toset(keys(aws_iam_role_policy_attachment.managed_policy_attachment)) == toset(["lambda-a-arn-aws-iam--aws-policy-service-role-AWSLambdaBasicExecutionRole"])
    error_message = "Claves de managed_policy_attachment distintas a v1.0.1"
  }
}
