# ---------------------------------------------------------------------------
# GitHub Actions roles (OIDC, no stored keys), one set per service repo:
#   <service>-ecr-push      only runs on the main branch; can push to its own ECR repo
#   <service>-deploy-<env>  only runs in the GitHub environment dev / prod;
#                           can look up the cluster (Kubernetes rights come later)
# They all share the OIDC provider created in the bootstrap stack.
# ---------------------------------------------------------------------------

data "aws_caller_identity" "current" {}

data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

locals {
  environments = ["dev", "prod"]

  # Immutable OIDC subject prefix: repo:OWNER@OWNER_ID/REPO@REPO_ID
  subject_prefix = {
    for name, svc in local.services :
    name => "repo:${var.github_owner}@${var.github_owner_id}/${svc.repo}@${svc.repo_id}"
  }

  deploy_roles = {
    for pair in setproduct(keys(local.services), local.environments) :
    "${pair[0]}-${pair[1]}" => { service = pair[0], env = pair[1] }
  }

  oidc_aud_key = "token.actions.githubusercontent.com:aud"
  oidc_sub_key = "token.actions.githubusercontent.com:sub"
}

# --- Push images to ECR (main branch only) ---------------------------------

data "aws_iam_policy_document" "push_trust" {
  for_each = local.services

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = local.oidc_aud_key
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = local.oidc_sub_key
      values   = ["${local.subject_prefix[each.key]}:ref:refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "ecr_push" {
  for_each = local.services

  name                 = "${var.project}-${each.key}-ecr-push"
  description          = "GitHub Actions (${each.value.repo}, main branch) pushes images to its own ECR repository."
  assume_role_policy   = data.aws_iam_policy_document.push_trust[each.key].json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "ecr_push" {
  for_each = local.services

  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "PushToOwnRepositoryOnly"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [aws_ecr_repository.service[each.key].arn]
  }
}

resource "aws_iam_role_policy" "ecr_push" {
  for_each = local.services

  name   = "ecr-push"
  role   = aws_iam_role.ecr_push[each.key].id
  policy = data.aws_iam_policy_document.ecr_push[each.key].json
}

# --- Deploy (only from the dev / prod GitHub environments) -----------------

data "aws_iam_policy_document" "deploy_trust" {
  for_each = local.deploy_roles

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = local.oidc_aud_key
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = local.oidc_sub_key
      values   = ["${local.subject_prefix[each.value.service]}:environment:${each.value.env}"]
    }
  }
}

resource "aws_iam_role" "deploy" {
  for_each = local.deploy_roles

  name                 = "${var.project}-${each.key}-deploy"
  description          = "GitHub Actions (${local.services[each.value.service].repo}, environment ${each.value.env}) deploys to the cluster."
  assume_role_policy   = data.aws_iam_policy_document.deploy_trust[each.key].json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "deploy" {
  statement {
    sid       = "DescribeCluster"
    actions   = ["eks:DescribeCluster"]
    resources = ["arn:aws:eks:${var.aws_region}:${data.aws_caller_identity.current.account_id}:cluster/${var.project}-*"]
  }
}

resource "aws_iam_role_policy" "deploy" {
  for_each = local.deploy_roles

  name   = "eks-describe-cluster"
  role   = aws_iam_role.deploy[each.key].id
  policy = data.aws_iam_policy_document.deploy.json
}
