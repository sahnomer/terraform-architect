# Bringing existing (console-built) resources under Terraform

Goal: adopt what exists **without recreating it**, then clean it up gradually. Importing touches a real
account, so confirm with the user before running anything that needs credentials, and use read-only roles
for discovery.

## Process
1. **Inventory** — what exists and who owns it. Read-only discovery: AWS Resource Explorer, `aws resourcegroupstaggingapi get-resources`,
   service-specific `describe-*`, AWS Config inventory if enabled. Group by layer (network, data, compute…)
   and by environment. Flag resources with no owner tag.
2. **Decide the target layout first** (see `layout.md`). Import into the final layer/state structure;
   moving resources between states later is painful.
3. **Write `import` blocks** (Terraform ≥ 1.5; `for_each` in import blocks ≥ 1.7):
   ```hcl
   import {
     to = aws_vpc.main
     id = "vpc-0abc123"
   }
   ```
4. **Generate draft config**: `terraform plan -generate-config-out=generated.tf` writes HCL for import
   targets that have no resource block yet. Treat it as a draft: it contains every attribute (including
   defaults and computed values), no variables, no modules.
5. **Refactor**: remove computed/default noise, introduce variables/locals/modules, add `default_tags`.
   Use `moved {}` blocks if you rename addresses after the import.
6. **Iterate until `terraform plan` shows no changes** (or only intentional ones, reviewed with the user).
   This "zero diff" plan is the proof that Terraform now describes reality.
7. **Then improve**: fix security findings (see `review-checklist.md`) as separate, reviewed changes —
   never mix adoption and modification in one apply.
8. **Prevent regression**: restrict console write access (SCPs / permission sets), add drift detection in CI.

## Pitfalls
- Some resources need several imports (e.g. a bucket and its policy, versioning, encryption, public access
  block are separate resources in provider v4+).
- Security group rules: import individual `aws_vpc_security_group_ingress_rule` resources by rule ID.
- Secrets (DB passwords) cannot be read back; use `manage_master_user_password` or `ignore_changes` on the
  password while migrating.
- Default VPCs / default resources: decide explicitly whether to manage or ignore them.
- Third-party tools (e.g. Terraformer, former2) can bootstrap large inventories; verify they are maintained
  and treat their output as drafts too.
