# orderflow-infra

Infrastructure-as-code for the **OrderFlow** portfolio project (Java services on AWS EKS).
This repo is built step by step; **Step 1 = foundation** (`bootstrap/`).

## What Step 1 creates

| Resource | Why |
|---|---|
| S3 state bucket (versioned, encrypted, private, TLS-only) | Terraform remote state with S3 native locking (`use_lockfile`) |
| GitHub OIDC provider + `orderflow-tf-plan` role | GitHub Actions gets short-lived AWS credentials. No access keys are stored in GitHub |
| AWS Budget with email alerts | Cost guardrail: alerts at 40% and 100% (actual) and 100% (forecast) |

## Security rules for this repo

- No AWS access keys anywhere: not in code, GitHub secrets, or Codespaces secrets.
- Local access uses IAM Identity Center (SSO) sessions; CI uses OIDC.
- The role ARN is an identifier, not a secret: store it as a GitHub Actions **variable**.
- `*.tfvars` and `backend.tf` are gitignored; commit only `*.example` files.
- gitleaks runs as a pre-commit hook and in CI; enable GitHub secret scanning + push protection.

## Quick start

```bash
# 0. Authenticate (no keys): aws configure sso && aws sso login --use-device-code
aws sts get-caller-identity

cd bootstrap
cp terraform.tfvars.example terraform.tfvars   # edit values (file is gitignored)
terraform init
terraform plan -out=tfplan
terraform apply tfplan

# Move state into the bucket we just created
cp backend.tf.example backend.tf               # set bucket = $(terraform output -raw state_bucket)
terraform init -migrate-state
rm -f terraform.tfstate terraform.tfstate.backup
```

Then in GitHub -> Settings -> Secrets and variables -> Actions -> **Variables**:

- `AWS_REGION` = `us-east-2`
- `AWS_PLAN_ROLE_ARN` = output `tf_plan_role_arn`

Run the **oidc-smoke-test** workflow. It should print an assumed-role ARN.

## Cost and teardown

Step 1 resources are free or cost pennies, so they stay for the life of the project.
Everything created in later steps (EKS, NAT, ALB, RDS) is destroyed after each session.
