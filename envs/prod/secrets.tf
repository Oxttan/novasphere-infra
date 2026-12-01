locals {
  # Un secret par environnement : /novasphere/dev/... et /novasphere/prod/...
  secret_parameter_name = "/${var.project}/${var.environment}/app_secret"
}

# value_wo (write-only) : la valeur est envoyée à AWS puis oubliée,
# elle n'apparaît ni dans le plan ni dans le state.
# Doc : https://developer.hashicorp.com/terraform/language/resources/ephemeral/write-only
resource "aws_ssm_parameter" "app_secret" {
  name             = local.secret_parameter_name
  description      = "Secret applicatif NovaSphere (${var.environment})"
  type             = "SecureString"
  value_wo         = var.app_secret
  value_wo_version = var.app_secret_version
}
