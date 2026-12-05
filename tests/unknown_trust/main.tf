# Módulo auxiliar de pruebas: pasa a assume_role_policy_json un valor que se conoce
# recién en el apply (terraform_data con timestamp()), como ocurriría al armar el
# trust policy con atributos de recursos que se crean en el mismo apply.

terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.project]
    }
  }
}

resource "terraform_data" "late_trust" {
  input = timestamp()
}

module "iam" {
  source = "../.."

  providers = {
    aws.project = aws.project
  }

  client      = "acme"
  project     = "demo"
  environment = "dev"

  iam_config = {
    "late-trust" = {
      functionality           = "signer"
      application             = "app"
      service                 = "iam"
      path                    = "/"
      type                    = "AWS"
      identifiers             = []
      principal_conditions    = []
      policies                = []
      assume_role_policy_json = terraform_data.late_trust.output
    }
    "regular" = {
      functionality        = "worker"
      application          = "app"
      service              = "lambda"
      path                 = "/"
      type                 = "Service"
      identifiers          = ["lambda.amazonaws.com"]
      principal_conditions = []
      policies             = []
    }
  }
}

output "role_keys" {
  value = keys(module.iam.iam_roles_info)
}
