# Amazon Linux 2023 : dnf et AWS CLI préinstallés (nécessaires au script d'amorçage)
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# Le module de l'équipe, appelé par tag : dev et prod utilisent exactement la même version.
module "webstack" {
  source = "git::https://github.com/Oxttan/terraform-aws-webstack.git?ref=v1.0.0"

  project               = var.project
  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  subnet_ids            = module.vpc.public_subnets
  ami_id                = data.aws_ami.al2023.id
  instance_type         = var.instance_type
  instance_profile_name = var.instance_profile_name
  min_size              = var.min_size
  max_size              = var.max_size
  page_message          = var.page_message

  # Référence à la ressource : Terraform crée le paramètre AVANT les instances qui le lisent.
  secret_parameter_name = aws_ssm_parameter.app_secret.name
}
