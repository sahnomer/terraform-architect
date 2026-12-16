# terraform-architect

A [Claude Code skill](https://docs.claude.com/en/docs/claude-code/skills) that makes Claude design, write,
review and import AWS infrastructure as Terraform the way a senior cloud architect does: it starts from
requirements (availability, RTO/RPO, compliance, budget, traffic shape, team skills), makes explicit
architecture decisions with trade-offs and approximate cost, then produces layered, secure-by-default
Terraform and validates it offline. It never runs `plan` or `apply` against a real account.

## What it covers

| Request | Path in `SKILL.md` |
|---|---|
| "Build / design infra for X" | Greenfield: requirements → decisions (ADRs) → sketch → layout → HCL → offline verify |
| "Add Y to our Terraform" | Read existing conventions first, then deliver the delta |
| "Review this .tf before prod" | `references/review-checklist.md`, findings by severity with fixes |
| "We built it in the console" | `references/brownfield-import.md` (import blocks, drift-free first plan) |
| "Why do people do X?" | Decision tables in `references/decisions.md` |

## Layout

```
SKILL.md                  entry point: workflow and when to read which reference
references/               requirements questionnaire, decision tables, cost, layout, conventions,
                          review checklist, brownfield import
assets/adr-template.md    template for architecture decision records
scripts/verify.sh         offline checks: terraform fmt, init -backend=false + validate per root,
                          optional tflint / checkov / trivy when installed
evals/                    three eval cases (greenfield SaaS, contradictory requirements,
                          review-before-prod) with expected outcomes for graders
```

## Install

```bash
# per project
git clone https://github.com/sahnomer/terraform-architect .claude/skills/terraform-architect
# or for every project
git clone https://github.com/sahnomer/terraform-architect ~/.claude/skills/terraform-architect
```

Claude Code picks the skill up automatically when a request is about Terraform or AWS infrastructure
(including Turkish requests such as "terraform yaz", "altyapı kur").

## Verify generated code

```bash
scripts/verify.sh ./infra
```

Requires `terraform` on the PATH. Nothing touches AWS: no backend, no credentials, no plan.

## Status

The scripts and references are usable today; `scripts/verify.sh` was checked against a deliberately
insecure sample and against invalid HCL. The three eval cases in `evals/` are written but have **not been
run yet**, so there is no measured score for the skill.

## License

[MIT](LICENSE)
