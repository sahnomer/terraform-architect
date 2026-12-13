# NNNN. <Decision title, e.g. "Use ECS Fargate for the API and workers">

- Status: proposed | accepted | superseded by NNNN
- Date: YYYY-MM-DD
- Drivers: <requirements that forced this decision, e.g. "budget $400/mo", "team has no Kubernetes experience", "99.9% availability">

## Context
What problem are we solving and what constraints apply? Two to five sentences.

## Decision
What we chose, stated plainly.

## Alternatives considered
| Option | Why not |
|---|---|
| <EKS> | <~$73/mo control plane + upgrade burden; team has no k8s experience> |
| <Lambda> | <long-running workers exceed 15 min; websocket connections> |

## Consequences
- Cost: <≈ +$X/month (approximate)>
- Accepted trade-offs / risks: <...>
- Revisit when: <e.g. "more than 10 services" or "traffic becomes spiky">
