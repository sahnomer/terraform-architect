# Repository, state and environment layout

## Recommended tree

```
infra/
├── modules/                    # reusable building blocks, no provider/backends inside
│   ├── network/                # VPC, subnets, NAT, endpoints (often wraps terraform-aws-modules/vpc)
│   ├── security-baseline/
│   ├── database/
│   ├── service/                # e.g. one ECS service or Lambda function + IAM + alarms
│   └── ...
├── live/
│   ├── _global/                # account-wide things: state bucket bootstrap, IAM OIDC provider, budgets
│   ├── dev/
│   │   ├── network/            # each folder = one root module = one state file
│   │   ├── security-baseline/
│   │   ├── data/
│   │   ├── platform/           # ECS cluster / EKS / shared ALB
│   │   ├── app-<name>/
│   │   └── observability/
│   └── prod/ (same layers)
├── docs/adr/
├── .tflint.hcl
└── .github/workflows/terraform.yml
```

Each root module under `live/` has: `versions.tf` (required_version, providers), `backend.tf`,
`providers.tf` (region, default_tags, optional assume_role), `main.tf`, `variables.tf`, `outputs.tf`,
`terraform.tfvars` (non-secret values only), and a short `README.md`.

## Why split state by layer
- **Blast radius**: an apply in `app-*` can only touch app resources. A wrong `count` cannot delete the VPC.
- **Speed**: smaller plans, faster refresh, fewer lock conflicts between teams.
- **Lifecycle**: network changes yearly, apps change daily; permissions can differ per layer (CI role for apps
  cannot modify networking).
- Cost of splitting: cross-layer wiring. Don't over-split: 4–7 layers per environment is typical.

Dependency order: `_global` → `network` → `security-baseline` → `data` → `platform` → `app-*` → `observability`.
Document it in the root README; CI should plan/apply in that order.

## Environments
- Prefer **directory per environment** (and ideally **account per environment**) over Terraform workspaces:
  separate backends, credentials and approvals; prod config is visible in review.
- Keep environments structurally identical; differences are only in tfvars (sizes, counts, Multi-AZ flags).
- Tools like Terragrunt or Terramate can remove backend/provider repetition; mention them as options, don't
  impose them on a team that doesn't use them.

## Backend

```hcl
terraform {
  backend "s3" {
    bucket       = "acme-tfstate-123456789012-eu-west-1"
    key          = "prod/network/terraform.tfstate"
    region       = "eu-west-1"
    encrypt      = true
    use_lockfile = true   # S3-native locking (Terraform >= 1.10); no DynamoDB table needed
  }
}
```

State bucket: versioning on, SSE-KMS or SSE-S3, public access block, TLS-only bucket policy, lifecycle on
noncurrent versions, access restricted to CI and admins. Bootstrap it once (`live/_global/bootstrap`, local
state then migrated, or a small CloudFormation stack) — say which.

## Cross-layer wiring — pick one per project
- **SSM Parameter Store**: producer writes `/acme/prod/network/vpc_id`; consumer reads with a data source.
  Loose coupling, readable by non-Terraform tools, no state access needed. Recommended default.
- **`terraform_remote_state`**: zero extra resources, but the consumer needs read access to the whole producer
  state (which may contain sensitive values) and couples to its output names.
- Explicit variables fed by CI/Terragrunt dependencies: most explicit, more plumbing.
