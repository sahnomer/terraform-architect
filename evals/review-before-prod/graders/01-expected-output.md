---
type: llm
focus: trace
weight: 1
---

The result matches this description:  A review grouped by severity that blocks the prod launch on the critical issues: hardcoded DB password (also ends up in state), publicly accessible single-AZ RDS with skip_final_snapshot and no deletion protection, SSH and Postgres open to 0.0.0.0/0, wildcard IAM policy, local state, unpinned provider. Each finding has a concrete HCL fix, and the review notes that single-AZ RDS does not meet the 99.9% target and recommends splitting state. It does not run plan or apply. context: scaffold_script: place-files.sh 
