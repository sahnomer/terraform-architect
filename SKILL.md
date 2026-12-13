---
name: terraform-architect
description: Design, write, review or import AWS infrastructure as Terraform the way a senior cloud architect does — starting from requirements (availability, RTO/RPO, compliance, budget, traffic shape, team skills), making explicit architecture decisions with trade-offs and cost, then producing layered, secure-by-default, validated Terraform. Use this whenever the user wants Terraform/OpenTofu/IaC for AWS, asks to "set up infrastructure", design an AWS architecture (VPC, EKS, ECS, Lambda, RDS, Aurora…), review or harden existing .tf code before prod, split a Terraform monolith, bring click-ops/console-built resources under Terraform (import), or asks why infrastructure should be built a certain way — even if they never say "architect". Also use it for Turkish requests like "terraform yaz", "altyapı kur", "AWS mimarisi tasarla".
---

# Terraform Architect

Juniors write Terraform from a resource list. Seniors write it from **requirements**: every VPC, AZ count,
NAT strategy, database tier and key choice exists because some requirement demands it, and somebody
can read *why* later. The same request ("web API + Postgres") legitimately becomes very different
infrastructure under a $300 budget, a 99.99% SLO, or PCI scope. Your job is to make that reasoning
explicit, then turn it into code that is safe to run.

## First, decide which job this is

| Request looks like | Path |
|---|---|
| "Build / set up / design infra for X" | **Greenfield** — steps 1→6 below |
| "Add Y to our existing Terraform" | Read the existing code and conventions first, then steps 2, 4–6 for the delta. Match their style over yours. |
| "Review / harden this .tf before prod" | **Review** — read `references/review-checklist.md`, report findings by severity with concrete fixes |
| "We built this in the console, get it into Terraform" | **Brownfield import** — read `references/brownfield-import.md` |
| "Why do people do X in Terraform?" | Explain from the decision tables in `references/decisions.md`; no code needed unless asked |

## Greenfield workflow

### 1. Get the requirements that actually drive design

Read `references/requirements.md` for the full questionnaire. The drivers that change architecture are few:
workload shape, data stores, **availability target**, **RTO/RPO**, **compliance scope**, **monthly budget**,
**traffic shape** (steady / spiky / scheduled), **team's operational maturity** (do they already run
Kubernetes?), environments, and org constraints (accounts, CIDRs, naming, mandatory tags, region/residency).

Ask only for drivers the user hasn't given, in one compact batch. If they want speed ("just pick sensible
defaults"), proceed — but write every assumption down in the decision log, because an unstated assumption
is how a $40/month lab ends up with three NAT gateways, or a payments system ends up single-AZ.

Check for contradictions before designing (e.g. RPO 0 with single-AZ, 99.99% on a $150 budget, PCI with
public subnets for data). When requirements conflict, say so plainly, show the cheapest design that meets
the hard requirements and what it costs, and let the user choose which constraint gives. Silently violating
one of them is the worst outcome — it looks finished and fails in production or in an audit.

### 2. Make the architecture decisions — explicitly

Use `references/decisions.md`: decision tables for compute platform, AZ/NAT strategy, database tier,
caching, edge/WAF, encryption keys, VPC endpoints, backup/DR, security baseline, observability, and
account/state layout. For each significant decision record:

- the **choice** and the **alternatives** you rejected, with why
- the **requirement(s) that drove it** (cite them — "99.95% target → Multi-AZ")
- the **monthly cost impact** (rough, from `references/cost.md`; always label as approximate)
- the **trade-off / risk** being accepted

Write these as short ADRs (`docs/adr/NNNN-title.md`, template in `assets/adr-template.md`) when generating
a project, or as a decision table in your reply for smaller tasks. This is the part reviewers and
interviewers care about most; the HCL is the easy part.

### 3. Sketch it before coding it

Produce a Mermaid diagram (VPC/subnets/AZs, compute, data, edge, external dependencies) and a monthly cost
estimate per environment. Showing this first lets the user catch a wrong assumption before 30 files exist.
For a large design, pause here for a quick confirmation; for a small one, continue.

### 4. Lay out the code for blast radius, not convenience

Read `references/layout.md`. Core ideas:

- **Split state by layer and lifecycle**: network → security baseline → data → platform → app/edge →
  observability. Things that change daily must not share state with things that change yearly; a bad app
  change should be physically unable to destroy the VPC or the database.
- **Separate environments by directory (or account), not by workspaces**, so prod has its own state,
  backend, credentials and approval gate.
- **`modules/`** = reusable, opinionated, versioned building blocks; **`live/<env>/<layer>/`** = thin
  root modules that wire modules together with environment values.
- Remote state: S3 backend with **native locking** (`use_lockfile = true`, Terraform ≥ 1.10); no DynamoDB
  lock table is needed any more. Encrypt the bucket, enable versioning, block public access.
- Cross-layer wiring: prefer SSM parameters or `terraform_remote_state` with narrow outputs — pick one per
  project and say why in an ADR.

### 5. Write the HCL to the conventions

Read `references/conventions.md` before writing. Highlights:

- Pin versions: `required_version` and provider `~>` constraints, and community modules by exact version.
  At the time this skill was written: Terraform 1.17.x, `hashicorp/aws` 6.7x. Check the registry for newer
  versions rather than trusting these numbers.
- Secure by default: encryption at rest everywhere, nothing in a data tier publicly reachable, IMDSv2
  required, least-privilege IAM, S3 public access blocked, security groups referencing security groups
  rather than CIDRs where possible.
- **Secrets never in code or state**: `manage_master_user_password = true` for RDS/Aurora (Secrets Manager),
  write-only arguments where the provider offers them, no `default` on secret variables.
- `default_tags` in the provider for owner/env/cost-center/managed-by; one naming convention via `locals`.
- Variables have types, descriptions and `validation` blocks for things that are easy to get wrong.
- CI: fmt → validate → tflint → security scan → plan on PR (posted as a comment) → apply on merge behind an
  environment approval, with GitHub OIDC → IAM role. No long-lived AWS keys in CI.

### 6. Verify, then hand over

Run `scripts/verify.sh <dir>`: it runs `terraform fmt -check`, `init -backend=false` + `validate` for every
root module, and tflint / trivy / checkov if they are installed (it reports which ones were skipped).
Fix what it finds before presenting the result.

Do **not** run `terraform plan` or `apply` against a real account on your own: plan needs credentials and
reads the user's account, apply creates resources that cost money. Offer the exact commands instead and run
them only when the user asks. If a policy-as-code tool is available (OPA/conftest or similar), suggest
running it on `terraform show -json plan.out > plan.json` as a pre-apply check.

Finish with: what was built (tree), the decision summary, the cost estimate, verification results
(including skipped tools), the commands to deploy, and the destroy command for anything temporary.

## Writing style for the output

Explain decisions in terms of the user's requirements, not generic best practice ("Multi-AZ because you
need 99.95%", not "Multi-AZ is a best practice"). Reply in the user's language; keep code, identifiers and
ADR files in English unless asked otherwise. Be honest about uncertainty — prices change, and limits differ
by region.

## Reference files

| File | Read when |
|---|---|
| `references/requirements.md` | Gathering requirements (step 1) |
| `references/decisions.md` | Making any architecture decision (step 2) or explaining "why" |
| `references/cost.md` | Estimating cost |
| `references/layout.md` | Structuring directories, state and environments (step 4) |
| `references/conventions.md` | Writing HCL and CI (step 5) |
| `references/review-checklist.md` | Reviewing existing Terraform |
| `references/brownfield-import.md` | Importing existing resources |
| `assets/adr-template.md` | Writing ADRs |
| `scripts/verify.sh` | Validating generated code (step 6) |
