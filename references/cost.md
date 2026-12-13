# Rough AWS cost reference

**Approximate us-east-1 on-demand prices, compiled 2026-12 from memory and public price lists. Always label
estimates as approximate and suggest the AWS Pricing Calculator or `infracost` for real numbers.** Other
regions are typically 5–20% higher. 1 month ≈ 730 hours.

| Item | Price | ≈ Monthly |
|---|---|---|
| NAT Gateway | $0.045/h + $0.045/GB processed | ~$33 each + data |
| Public IPv4 address (any, incl. EIP, ALB, NAT) | $0.005/h | ~$3.65 each |
| EKS control plane (standard support) | $0.10/h | ~$73 per cluster (extended support is ~6× higher) |
| ALB | ~$0.0225/h + LCU | ~$16–25 + traffic |
| Fargate (Linux/x86) | ~$0.0405 per vCPU-h, ~$0.0044 per GB-h | 0.25 vCPU/0.5 GB ≈ $9; 1 vCPU/2 GB ≈ $36 per task (Graviton ~20% cheaper) |
| Lambda | $0.20 per 1M requests + ~$0.0000167 per GB-s | often < $5 for small APIs |
| API Gateway HTTP API | ~$1.00 per 1M requests | |
| RDS PostgreSQL db.t4g.micro single-AZ | ~$0.016/h | ~$12 + storage (gp3 ~$0.115/GB-mo) |
| RDS db.t4g.medium Multi-AZ | ~$0.13/h | ~$95 + storage ×2 |
| Aurora PostgreSQL db.r6g.large | ~$0.26/h per instance | ~$190 per instance + I/O or I/O-Optimized |
| Aurora Serverless v2 | ~$0.12 per ACU-h | 0.5 ACU floor ≈ $44; can scale to 0 on supported versions |
| DynamoDB on-demand | ~$0.625 per 1M writes, ~$0.125 per 1M reads (2024 price cut) | |
| ElastiCache cache.t4g.micro | ~$0.016/h | ~$12 per node |
| Interface VPC endpoint | ~$0.01/h per AZ + $0.01/GB | ~$7.3 per endpoint per AZ |
| Gateway endpoint (S3, DynamoDB) | free | 0 |
| KMS customer-managed key | $1/key/month + $0.03 per 10k requests | |
| AWS WAF | $5 per web ACL + $1 per rule + $0.60 per 1M requests | ~$10–20 base |
| CloudWatch Logs ingestion | ~$0.50/GB (Standard class) | storage $0.03/GB-mo |
| CloudTrail | first management-event trail free; data events $0.10 per 100k | |
| GuardDuty / Config / Security Hub | usage-based | typically $10–100+ for small accounts |
| S3 Standard | ~$0.023/GB-mo | |
| Data transfer out to internet | ~$0.09/GB after first 100 GB free | |
| Cross-AZ data transfer | $0.01/GB each direction | |

## Common cost traps worth calling out
- NAT data processing on S3/ECR pulls when gateway/interface endpoints are missing.
- Public IPv4 charges on every public-facing resource.
- EKS clusters falling into extended support (version not upgraded).
- Log groups without retention; DEBUG logs in prod.
- Multi-AZ NAT + interface endpoints in every AZ for a dev environment.
- Idle dev environments 24/7 — suggest schedules or ephemeral environments.
