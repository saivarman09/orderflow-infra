variable "aws_region" {
  description = "AWS region."
  type        = string
  default     = "us-east-2"
}

variable "project" {
  description = "Short project name used in resource names and tags."
  type        = string
  default     = "orderflow"
}

variable "github_owner" {
  description = "GitHub user that owns the service repos."
  type        = string
  default     = "saivarman09"
}

variable "github_owner_id" {
  description = "Numeric GitHub owner ID. Repos created after 2026-07-15 use it in the OIDC subject."
  type        = string
  default     = "207733460"
}

variable "ecr_keep_images" {
  description = "How many images to keep per ECR repository. Older ones expire."
  type        = number
  default     = 10
}
