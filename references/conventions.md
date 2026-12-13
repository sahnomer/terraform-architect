# HCL and CI conventions

## Versions
```hcl
terraform {
  required_version = ">= 1.11, < 2.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 6.0" }
  }
}
```
Pin community modules exactly (`version = "6.0.1"`), check the registry for the current release, and commit
`.terraform.lock.hcl` (with `terraform providers lock -platform=linux_amd64 -platform=darwin_arm64` so CI and
laptops agree).

## Provider
```hcl
provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Environment = var.environment
      Owner       = var.owner
      CostCenter  = var.cost_center
      ManagedBy   = "terraform"
      Repository  = "github.com/acme/infra"
    }
  }
}
```

## Naming
One `locals { name = "${var.project}-${var.environment}" }` and derive everything from it. Names must be
predictable for humans grepping the console and for IAM policies scoped by prefix.

## Variables
- Always `type` and `description`; `validation` for CIDRs, enums (environment), sizes, and anything a typo
  could turn into an outage or a bill.
- No defaults for things that must be chosen consciously per environment (instance size in prod, Multi-AZ).
- Secrets: never as variables with defaults, never in tfvars. Use `manage_master_user_password = true`,
  Secrets Manager/SSM references, or write-only (`*_wo`) arguments where available, so they stay out of state.
- Mark outputs that carry sensitive data `sensitive = true` (this hides them from CLI output, not from state).

## Resources
- `for_each` over maps instead of `count` for anything that may be reordered (stable addresses).
- `lifecycle { prevent_destroy = true }` on stateful prod resources (databases, state bucket, KMS keys) —
  combined with `deletion_protection` where the service has it.
- Use `moved {}` blocks when refactoring addresses, `import {}` blocks for adoption, `removed {}` to stop
  managing without destroying.
- IAM policies via `aws_iam_policy_document` data sources, scoped by resource ARN, no `"*"` actions.
- Security groups: separate `aws_vpc_security_group_ingress_rule`/`egress_rule` resources (not inline
  rules), referencing other security groups instead of CIDRs inside the VPC.
- Avoid provisioners and `null_resource` scripts; if unavoidable, document why.
- No hardcoded account IDs, regions or AMI IDs — use data sources (`aws_caller_identity`, `aws_region`, SSM
  public parameters for AMIs).

## Security defaults checklist (apply unless a requirement says otherwise)
S3: public access block, SSE, versioning for important data, TLS-only policy, ownership controls (ACLs off).
EC2/launch templates: IMDSv2 required (`http_tokens = "required"`), EBS encrypted, no public IP unless needed.
RDS/Aurora: `publicly_accessible = false`, `storage_encrypted = true`, backups, deletion protection (prod),
IAM auth optional, Performance Insights / Database Insights where useful.
EKS: private endpoint or public endpoint restricted by CIDR, envelope encryption of secrets, access entries
(not aws-auth ConfigMap), Pod Identity or IRSA for workload IAM, managed add-ons pinned.
Logs: retention set on every log group; ALB/CloudFront/VPC flow logs where compliance asks for them.

## CI pipeline (GitHub Actions example shape)
1. `terraform fmt -check -recursive`
2. `terraform init -backend=false && terraform validate` per changed root module
3. `tflint --recursive`
4. Security scan (trivy config / checkov)
5. On PR: `terraform plan -out=plan.out`, post summary as a PR comment; optionally `infracost` diff and a
   policy check (OPA/conftest, or this repo's `guardrail`) on `terraform show -json plan.out`
6. On merge to main: apply the **saved plan** per environment, prod behind a GitHub Environment with required
   reviewers
7. Auth: `aws-actions/configure-aws-credentials` with OIDC → an IAM role per environment and per permission
   level (plan role read-only, apply role write); no AWS access keys in secrets
8. Scheduled drift detection: nightly `plan -detailed-exitcode`, alert on exit code 2
