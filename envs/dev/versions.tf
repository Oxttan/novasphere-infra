terraform {
  # 1.11 : arguments en écriture seule (value_wo) ; 1.10 : variables ephemeral et use_lockfile S3
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region

  # Tags posés automatiquement sur toutes les ressources qui les supportent
  default_tags {
    tags = {
      Project     = var.project
      Environment = var.environment
      Owner       = var.owner
      ManagedBy   = "terraform"
    }
  }
}
