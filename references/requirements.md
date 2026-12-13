# Requirements questionnaire

Ask only what is missing. Group questions; never interrogate one at a time. Each item notes **what it
changes** so you can skip questions whose answer would not change the design.

## Workloads
- What runs? (HTTP API / web app, background workers, scheduled jobs, event consumers, static site, ML inference)
  → compute platform, scaling model
- Container image already? Language/runtime? Long-running connections (websockets, gRPC streaming)?
  → Lambda is a poor fit for long connections or >15 min jobs
- Expected load: steady RPS, peak RPS, and **shape** — steady, spiky (×10+ bursts), scheduled, near-zero idle
  → serverless vs always-on, autoscaling strategy
- Public or internal? → ALB/API Gateway/CloudFront, WAF, private-only

## Data
- Stores: relational (Postgres/MySQL), key-value (DynamoDB), cache (Redis/Valkey), object (S3), search, queues
- Size now / in a year, read-write ratio, connection count (Lambda + RDS → RDS Proxy)
- Data classification: PII, card data, health data → compliance scope, encryption keys, logging

## Non-functional (the real architecture drivers)
- **Availability target** (99.5 / 99.9 / 99.95 / 99.99) — 99.9 ≈ 43 min/month downtime, 99.99 ≈ 4.3 min
- **RTO** (how long to recover) and **RPO** (how much data may be lost)
- **Compliance**: none / SOC 2 / PCI DSS / HIPAA-like / ISO 27001; data residency (region constraints)
- **Budget**: monthly ceiling per environment; is prod budget different from dev?
- Security posture: who needs access, SSO/Identity Center, break-glass

## Team & organisation
- Team size and skills — **do they already operate Kubernetes in production?** (EKS without that skill is a
  liability, not a feature)
- Existing AWS Organization / account structure? Landing zone (Control Tower)?
- CIDR plan (avoid overlaps with on-prem / other VPCs / VPN), naming convention, mandatory tags
- CI system (GitHub Actions / GitLab / CodePipeline), where state should live
- Environments: dev / staging / prod; which ones need production parity

## Quick defaults (only when the user asks you to pick)
State each as an assumption in the decision log:
- 99.9%, RTO 1h, RPO 15 min, no compliance scope, 2 AZs, dev + prod, one region (user's nearest),
  team does not run Kubernetes, budget: ask — never assume unlimited.
