# Architecture decision tables (AWS)

Each table maps requirements to a default choice. They are starting points, not laws: when the
user's situation differs, decide differently and say why. Costs are rough monthly figures — see `cost.md`.

## Contents
1. Compute platform
2. AZ count and NAT strategy
3. Database
4. Caching
5. Edge, ingress and WAF
6. Encryption keys
7. VPC endpoints
8. Backup and DR
9. Security baseline
10. Observability baseline
11. Accounts and state
12. Contradiction checks

## 1. Compute platform

| Situation | Choose | Why / trade-off |
|---|---|---|
| Spiky or near-zero idle traffic, short requests (<15 min), event-driven | **Lambda** (+ API Gateway HTTP API or Function URL/ALB) | Pay per use, scales to zero. Cold starts, 15-min limit, connection storms on RDS (use RDS Proxy or DynamoDB). |
| Containerised services, steady traffic, small team without k8s skills | **ECS on Fargate** | No cluster to operate, per-task IAM, simple autoscaling. Less ecosystem than k8s, per-vCPU price above EC2. |
| Many services (≈10+), team already runs Kubernetes, need k8s ecosystem (operators, Helm, service mesh) | **EKS** (managed node groups or Karpenter; Graviton) | Most flexible, portable. ~$73/mo control plane per cluster plus real operational burden: upgrades every ~4 months of support window, add-ons, IAM/IRSA or Pod Identity. |
| Steady heavy compute, cost-critical, ops skills available | ECS/EKS on **EC2** with Savings Plans / Spot | Cheapest at scale, more to manage. |
| Static frontend | **S3 + CloudFront** (OAC) | Almost free, global. |

Team maturity is a first-class input: choosing EKS for a two-person team that has never run Kubernetes
trades a small AWS bill for a large people bill and more incidents.

## 2. AZ count and NAT strategy

| Requirement | Choose |
|---|---|
| Dev / lab, cost first | 2 AZs (many services require it), **no NAT** (public subnets for nodes with tight SGs) or a **single NAT**; add S3/DynamoDB gateway endpoints |
| Prod 99.9% | 2–3 AZs, **single NAT** acceptable if the team accepts AZ-failure egress loss, else one per AZ |
| Prod ≥ 99.95% or egress-critical | 3 AZs, **NAT per AZ** (a single NAT is a cross-AZ single point of failure and adds cross-AZ data charges) |
| Heavy S3/DynamoDB traffic from private subnets | Always add **gateway endpoints** (free) — NAT data processing (~$0.045/GB) on S3 traffic is a classic bill spike |
| Heavy egress to the internet | Consider NAT instances / egress via a shared inspection VPC in multi-account setups |

## 3. Database

| Requirement | Choose |
|---|---|
| Dev/low budget, relational | RDS single-AZ, Graviton `db.t4g.*`, gp3 storage, automated backups 7 days |
| Prod 99.9–99.95% relational | RDS **Multi-AZ** (or Multi-AZ cluster for faster failover + readable standbys) |
| Prod ≥ 99.95%, RPO ≈ seconds, read scaling | **Aurora** with replicas in ≥2 AZs; Global Database if cross-region RTO/RPO required |
| Spiky/unpredictable relational load | **Aurora Serverless v2** (scales in ACUs; can scale to 0 on recent engine versions — verify for the chosen engine) |
| Key-value access patterns, massive scale, serverless | **DynamoDB** on-demand (switch to provisioned + autoscaling when traffic is predictable); PITR on |
| Lambda → relational | **RDS Proxy** to avoid connection exhaustion |

Always: not publicly accessible, in private/isolated subnets, encrypted, `manage_master_user_password = true`,
deletion protection in prod, final snapshot on destroy in prod, parameter group managed in code.

## 4. Caching
- Read-heavy or session data → ElastiCache (Valkey/Redis OSS) or ElastiCache Serverless for spiky loads.
- Multi-AZ with automatic failover in prod; encryption in transit + at rest; auth token / IAM auth.
- Do not add a cache "just in case": it is another stateful thing to operate. Tie it to a requirement (latency, DB offload).

## 5. Edge, ingress and WAF

| Situation | Choose |
|---|---|
| Containers behind HTTP | ALB (HTTPS with ACM cert, HTTP→HTTPS redirect, access logs to S3) |
| Lambda API | API Gateway HTTP API (cheaper, simpler) unless REST API features are needed (usage plans, request validation, WAF directly on the API) |
| Global users / static assets / DDoS posture | CloudFront in front (also allows caching and Shield Standard at edge) |
| Public + compliance (PCI/SOC 2) or known abuse | **AWS WAF** with AWS managed rule groups + rate-based rule |
| Internal only | Internal ALB / private API, no public subnets for the app tier |

## 6. Encryption keys

| Situation | Choose |
|---|---|
| No compliance scope | AWS-managed keys (free, zero ops) |
| Compliance requires key control, separation of duties, cross-account sharing, or key-policy auditing | **Customer-managed KMS keys** (~$1/key/month + requests), per data domain, rotation enabled |

## 7. VPC endpoints
- **Gateway endpoints (S3, DynamoDB)**: always — free and they remove NAT charges.
- **Interface endpoints** (ECR api/dkr, STS, Secrets Manager, SSM, CloudWatch Logs, KMS…): when workloads
  must not traverse the internet (compliance) or to remove NAT entirely. Cost ≈ $7/month per endpoint per AZ, so
  10 endpoints × 3 AZs ≈ $220/month — a real budget item; justify it.

## 8. Backup and DR

| RTO / RPO | Choose |
|---|---|
| RTO hours, RPO 24h | Automated snapshots, AWS Backup daily plan |
| RPO minutes | PITR (RDS/Aurora/DynamoDB), AWS Backup continuous backups |
| Region-loss survivability | Cross-region backup copy (AWS Backup) — pilot light; Aurora Global Database / DynamoDB global tables for warm standby |
| Ransomware / account compromise concern | Backup vault in a separate account, vault lock |

Untested backups are not backups — recommend a restore drill and say so.

## 9. Security baseline
- Always: CloudTrail (multi-region, log file validation, to a locked-down bucket), IAM Access Analyzer,
  S3 account-level public access block, EBS default encryption, IMDSv2 required.
- Compliance scope or prod at scale: GuardDuty, Security Hub, AWS Config (with conformance packs), centralised
  logging account.
- Humans via IAM Identity Center (SSO), not IAM users; CI via OIDC roles.

## 10. Observability baseline
- CloudWatch log groups **with retention set** (infinite retention silently accumulates cost).
- Alarms on the SLO signals: 5xx rate, latency p99, DB CPU/connections/free storage, queue age.
- Container Insights / Application Signals or Prometheus (AMP) + Grafana (AMG) depending on team habits.
- Budgets + Cost Anomaly Detection in every account.

## 11. Accounts and state
- Small/solo: one account per environment is the minimum sane split for prod; a single shared account is acceptable only for labs.
- Growing org: AWS Organizations with OUs (security, infrastructure, workloads/prod, workloads/non-prod, sandbox), SCPs.
- State per environment per layer (see `layout.md`).

## 12. Contradiction checks (run before designing)

| If the user says… | …and also… | Flag it |
|---|---|---|
| RPO = 0 | single-AZ or async-only replication | Zero data loss needs synchronous replication (Multi-AZ); cross-region RPO 0 is not realistic with async replication |
| 99.99% | single region, single NAT, budget < several hundred $ | 99.99% needs multi-AZ everything and usually multi-region thinking; show the real cost |
| PCI / HIPAA-like | public subnets for data, AWS-managed keys only where key control is required, no logging | Compliance scope conflicts |
| "Scale to zero" | EKS / always-on NAT / provisioned RDS | Fixed costs remain |
| Tight budget | interface endpoints everywhere, WAF, multi-NAT | Show the cost of each and ask which to drop |

When a contradiction exists: present 2–3 options with what each satisfies, what it gives up, and monthly cost.
