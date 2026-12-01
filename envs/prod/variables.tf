variable "project" {
  description = "Nom court du projet."
  type        = string
  default     = "novasphere"
}

variable "environment" {
  description = "Environnement déployé par ce répertoire."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment doit valoir \"dev\" ou \"prod\"."
  }
}

variable "owner" {
  description = "Équipe ou personne responsable (tag Owner)."
  type        = string
}

variable "region" {
  description = "Région AWS (le Learner Lab impose us-east-1)."
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "Plage d'adresses du VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "instance_type" {
  description = "Type des instances web."
  type        = string
  default     = "t3.micro"
}

variable "min_size" {
  description = "Nombre minimal d'instances."
  type        = number
  default     = 2
}

variable "max_size" {
  description = "Nombre maximal d'instances."
  type        = number
  default     = 3
}

variable "instance_profile_name" {
  description = "Profil IAM des instances (le Learner Lab interdit d'en créer un : LabInstanceProfile)."
  type        = string
  default     = "LabInstanceProfile"
}

variable "page_message" {
  description = "Message affiché sur la page d'accueil."
  type        = string
  default     = "NovaSphere : premiere mise en ligne par la CI"
}

# Secret applicatif : ephemeral = jamais écrit dans le plan ni dans le state.
# Pas de valeur par défaut : il vient de TF_VAR_app_secret (secret GitHub en CI).
# Doc : https://developer.hashicorp.com/terraform/language/values/variables#exclude-values-from-state
variable "app_secret" {
  description = "Valeur du secret applicatif, écrite dans Parameter Store en écriture seule."
  type        = string
  sensitive   = true
  ephemeral   = true

  validation {
    condition     = length(var.app_secret) >= 16
    error_message = "app_secret doit faire au moins 16 caractères."
  }
}

# value_wo n'est jamais relu par Terraform : pour faire tourner le secret,
# on change sa valeur ET on incrémente cette version.
variable "app_secret_version" {
  description = "Version du secret ; à incrémenter pour pousser une nouvelle valeur."
  type        = number
  default     = 1
}
