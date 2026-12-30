output "ecr_repository_urls" {
  description = "Where each service pushes its image."
  value       = { for name, repo in aws_ecr_repository.service : name => repo.repository_url }
}

output "ecr_push_role_arns" {
  description = "Value for each service repo's AWS_ECR_PUSH_ROLE_ARN variable."
  value       = { for name, role in aws_iam_role.ecr_push : name => role.arn }
}

output "deploy_role_arns" {
  description = "Value for each service repo's AWS_DEPLOY_ROLE_ARN environment variable."
  value       = { for name, role in aws_iam_role.deploy : name => role.arn }
}
