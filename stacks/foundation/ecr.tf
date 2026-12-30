# ---------------------------------------------------------------------------
# One ECR repository per service. Image tags are the git SHA and are immutable.
# ---------------------------------------------------------------------------

locals {
  # The numeric repo IDs come from api.github.com/repos/<owner>/<repo> (public values).
  services = {
    "catalog-service" = { repo = "orderflow-catalog-service", repo_id = "1485987190" }
    "order-service"   = { repo = "orderflow-order-service", repo_id = "1494347215" }
    "web-ui"          = { repo = "orderflow-web-ui", repo_id = "1506408023" }
  }
}

resource "aws_ecr_repository" "service" {
  for_each = local.services

  name                 = "${var.project}/${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true # sandbox: lets "destroy" remove a repository that still has images

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

resource "aws_ecr_lifecycle_policy" "service" {
  for_each = aws_ecr_repository.service

  repository = each.value.name
  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep the last ${var.ecr_keep_images} images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.ecr_keep_images
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}
