# State partagé dans le bucket S3 de l'équipe, verrou natif S3 (use_lockfile, sans DynamoDB).
# Le nom du bucket dépend du lab du référent AWS : il est passé à l'init (configuration partielle),
#   terraform init -backend-config="bucket=<nom-du-bucket>"
# ce qui permet au suppléant de basculer sur son propre lab sans modifier le code.
# Doc : https://developer.hashicorp.com/terraform/language/backend/s3
terraform {
  backend "s3" {
    key          = "novasphere/prod/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
