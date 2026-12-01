output "alb_dns_name" {
  description = "Nom DNS de l'ALB."
  value       = module.webstack.alb_dns_name
}

output "alb_url" {
  description = "URL de la page servie par l'ALB."
  value       = "http://${module.webstack.alb_dns_name}"
}

output "vpc_id" {
  description = "ID du VPC."
  value       = module.vpc.vpc_id
}

output "secret_parameter_name" {
  description = "Chemin du secret dans Parameter Store (le nom, pas la valeur)."
  value       = aws_ssm_parameter.app_secret.name
}
