variable "aws_region" {
  description = "AWS region for the state bucket and budget alerts."
  type        = string
  default     = "us-east-2"
}

variable "project" {
  description = "Short project name used in resource names and tags."
  type        = string
  default     = "orderflow"
}

variable "github_owner" {
  description = "GitHub user or org that owns the repos (used in the OIDC trust policy)."
  type        = string
}

variable "infra_repo" {
  description = "Name of the GitHub repo that holds this Terraform code."
  type        = string
  default     = "orderflow-infra"
}

variable "alert_email" {
  description = "Email address that receives AWS Budget alerts."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget in USD. Alerts fire at 40% and 100% (actual) and 100% (forecast)."
  type        = number
  default     = 50
}

variable "create_github_oidc_provider" {
  description = "Set to false if this AWS account already has the GitHub OIDC provider (only one is allowed per account)."
  type        = bool
  default     = true
}

variable "github_owner_id" {
  description = "Numeric ID of the GitHub owner (user or org). Needed because repos created after 2026-07-15 use immutable OIDC subjects that include IDs."
  type        = string
  default     = null
}

variable "infra_repo_id" {
  description = "Numeric ID of the infra GitHub repo. Needed together with github_owner_id (immutable OIDC subject)."
  type        = string
  default     = null
}