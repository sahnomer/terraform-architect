# Terraform review checklist

Report findings grouped by severity (**Critical / High / Medium / Low**), each with: file:line, what is
wrong, why it matters *in their context*, and the concrete fix (HCL snippet). Start with a one-paragraph
verdict ("safe to apply after fixing the 2 critical items" / "do not apply"). Mention what is good too —
reviews that only list problems are harder to act on.

## Critical (data loss, breach, or outage risk)
- Secrets in code, tfvars, or variable defaults (passwords, keys, tokens); secrets that will land in state
- Datastores publicly accessible (`publicly_accessible = true`, DB in public subnet, SG open to 0.0.0.0/0)
- Admin ports (22, 3389, DB ports) open to the world; `0.0.0.0/0` / `::/0` ingress generally
- IAM `Action = "*"` / `Resource = "*"`, `iam:PassRole` on `*`, wildcard trust policies
- S3 buckets public (policy Principal `*`, ACLs, missing public access block)
- Stateful resources with no deletion protection / `prevent_destroy` in prod, `skip_final_snapshot = true` in prod
- Local state or state in a bucket without encryption/versioning/locking for a shared environment

## High
- Unpinned provider or module versions (`version` missing, `>=` only, modules from a git branch)
- One giant state for everything (network + DB + apps) — blast radius
- Encryption at rest missing (EBS, RDS, S3, SNS/SQS, EFS); IMDSv1 allowed
- Single-AZ resources where the stated availability target requires Multi-AZ
- `count` on lists of named things (index shift destroys/recreates resources)
- Hardcoded account IDs, regions, AMI IDs, ARNs
- CI uses long-lived access keys

## Medium
- No `default_tags` / missing ownership and cost tags
- Log groups without retention; no alarms on key signals
- Variables without types/descriptions/validation; magic numbers
- Inline SG rules mixed with separate rule resources (perpetual diffs)
- Missing gateway endpoints while private subnets use NAT for S3/DynamoDB
- `depends_on` used to paper over missing references

## Low
- Formatting, naming inconsistency, unused variables/outputs, missing README per root module

## How to review
1. Read structure first: which root modules/states exist, backends, versions.
2. Run `scripts/verify.sh` on the directory (fmt/validate/tflint/scanners if present).
3. Read resources against the checklist; cross-check against the user's stated requirements
   (availability, compliance, budget) — a design can be "clean" and still wrong for their SLO.
4. If a plan JSON is available, review what will actually change (replacements!) — `terraform show -json`.
5. Propose a prioritised fix order; offer to apply fixes.
