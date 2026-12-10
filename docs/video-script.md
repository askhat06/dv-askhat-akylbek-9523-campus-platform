# Demo video script (3–5 min)

Record the screen with OBS or Loom, upload it as unlisted to YouTube or Google Drive, and put the link in the report.
Before recording, open these tabs: the app, the GitHub repo, Actions, GCP Console (VM instances, Secret Manager, Logs Explorer),
and Grafana (`kubectl -n monitoring port-forward svc/dv-askhat-akylbek-9523-monitoring-grafana 3000:80`).
In a terminal, run `$env:KUBECONFIG="$HOME\.kube\dv-askhat.yaml"`.

| Time | Show | Say (in short) |
|---|---|---|
| 0:00–0:20 | README, the variant table | "Travel grants, variant dv-askhat-akylbek-9523, GCP, k3s on two nodes." |
| 0:20–0:50 | http://34.170.168.123: create a grant (destination, amount), then `/info` | "This is the app. `/info` shows the version and git SHA deployed by the pipeline." |
| 0:50–1:20 | `kubectl get nodes -o wide`, `kubectl -n dv-askhat-akylbek-9523 get pods,hpa -o wide` | "Two nodes. The DB node is in the private subnet with no external IP. HPA targets 50%, from 2 to 6 replicas." |
| 1:20–1:50 | GCP Console: VPC 10.95.0.0/16, firewall, Secret Manager (names only) | "Only 80/443 are public. SSH goes through IAP. Secrets live in Secret Manager and are synced into Kubernetes." |
| 1:50–2:30 | GitHub: the ruleset, PR #22 (red pip-audit, then green), Actions: cd run | "main is protected by six required checks. A vulnerable dependency was blocked, then fixed. Merging to main deploys automatically." |
| 2:30–3:10 | Actions: a release run with **Review deployments → Approve** (v1.0.0), then the rollback run | "A release needs my approval for prod. Rollback is one workflow run with a previous tag." |
| 3:10–3:40 | Grafana dashboard "Travel grants", the Alerts page | "RPS, 5xx, p95, Postgres and ClickHouse. Alerts: 5xx > 1%, p95 > 700 ms. I fired PostgresDown on purpose." |
| 3:40–4:10 | Logs Explorer: `jsonPayload.request_id="demo-173107-askhat"` | "Fluent Bit sends to Cloud Logging, retention 7 days. I can find one request by its id." |
| 4:10–4:40 | `gcloud storage ls gs://dv-askhat-akylbek-9523-backups/postgres/`, `docs/evidence/04-backup-restore.txt` | "Backup at 05:00 UTC to GCS, kept 7 days. The restore was tested: delete, then restore, and the rows came back." |
| 4:40–5:00 | `infra/terraform`, `docs/adr`, `docs/cost.md` | "Everything is in Terraform, four ADRs, about $110 a month. After grading I run terraform destroy." |
