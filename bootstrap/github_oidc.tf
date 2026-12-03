# ---------------------------------------------------------------------------
# GitHub Actions -> AWS with OIDC (no long-lived access keys anywhere).
# The trust policy pins WHICH repo / event / branch may assume the role.
# More roles (ECR push, EKS deploy, terraform apply) are added in later steps.
# ---------------------------------------------------------------------------

locals {
  github_oidc_url = "https://token.actions.githubusercontent.com"
  github_oidc_aud = "token.actions.githubusercontent.com:aud"
  github_oidc_sub = "token.actions.githubusercontent.com:sub"
}

resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 1 : 0

  url            = local.github_oidc_url
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 0 : 1

  url = local.github_oidc_url
}

# GitHub repos created after 2026-07-15 put numeric owner/repo IDs in the OIDC
# subject (repo:OWNER@OWNER_ID/REPO@REPO_ID:...). Older repos use repo:OWNER/REPO:...
locals {
  github_infra_subject = var.github_owner_id != null && var.infra_repo_id != null ? "repo:${var.github_owner}@${var.github_owner_id}/${var.infra_repo}@${var.infra_repo_id}" : "repo:${var.github_owner}/${var.infra_repo}"
}

locals {
  github_oidc_provider_arn = var.create_github_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : data.aws_iam_openid_connect_provider.github[0].arn
}

# --- Role: terraform plan (read-only) ---------------------------------------

data "aws_iam_policy_document" "tf_plan_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = local.github_oidc_aud
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = local.github_oidc_sub

      values = [
        "${local.github_infra_subject}:pull_request",
        "${local.github_infra_subject}:ref:refs/heads/main",
      ]
    }
  }
}

resource "aws_iam_role" "tf_plan" {
  name                 = "${var.project}-tf-plan"
  description          = "GitHub Actions (${var.github_owner}/${var.infra_repo}) runs terraform plan with read-only access."
  assume_role_policy   = data.aws_iam_policy_document.tf_plan_trust.json
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "tf_plan_readonly" {
  role       = aws_iam_role.tf_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

data "aws_iam_policy_document" "tf_state_access" {
  statement {
    sid       = "ListStateBucket"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.tfstate.arn]
  }

  statement {
    sid       = "ReadState"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.tfstate.arn}/*"]
  }

  # plan only needs to create/remove the lock file, never to write state itself.
  statement {
    sid       = "ManageLockFilesOnly"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.tfstate.arn}/*.tflock"]
  }
}

resource "aws_iam_role_policy" "tf_plan_state" {
  name   = "tfstate-access"
  role   = aws_iam_role.tf_plan.id
  policy = data.aws_iam_policy_document.tf_state_access.json
}
