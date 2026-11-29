output "state_bucket" {
  description = "S3 bucket that stores Terraform state."
  value       = aws_s3_bucket.tfstate.id
}

output "github_oidc_provider_arn" {
  description = "IAM OIDC provider that trusts GitHub Actions."
  value       = local.github_oidc_provider_arn
}

output "tf_plan_role_arn" {
  description = "Role ARN for the AWS_PLAN_ROLE_ARN GitHub Actions variable (an identifier, not a secret)."
  value       = aws_iam_role.tf_plan.arn
}
