# Monthly cost estimate (GCP, us-central1)

Assumes 730 hours a month and on-demand list prices from December 2026. Free-tier credits are not counted, so this is the worst case.
Check the figures in the [Google Cloud Pricing Calculator](https://cloud.google.com/products/calculator) before you rely on them.

| Item | Size | Unit price | Monthly |
|---|---|---|---|
| Compute: k3s server VM | e2-standard-2 (2 vCPU, 8 GB) | $0.067 / h | $48.92 |
| Compute: k3s agent VM | e2-standard-2 | $0.067 / h | $48.92 |
| Boot disks | 2 × 30 GB pd-balanced | $0.10 / GB-month | $6.00 |
| Static external IP (server, in use) | 1 | $0.005 / h | $3.65 |
| Cloud NAT gateway (private subnet) | 1 VM | $0.0014 / h + $0.045 / GB | ≈ $1.50 |
| Artifact Registry | ≈ 2 GB of images | 0.5 GB free, then $0.10 / GB | ≈ $0.15 |
| Cloud Storage (backups + files) | < 1 GB, 7-day lifecycle on backups | $0.020 / GB | < $0.05 |
| Secret Manager | 12 secrets, about 15 active versions | $0.06 / version, 10k accesses $0.03 | ≈ $1.00 |
| Cloud Logging | < 5 GB a month, 7-day retention bucket | first 50 GiB free | $0.00 |
| Cloud Monitoring | self-hosted Prometheus in the cluster | – | $0.00 |
| Egress | < 1 GB | first 1 GB free | ≈ $0.00 |
| **Total** | | | **≈ $110 / month** |

## How it could be cheaper
* **Spot VMs** for the agent ($0.034 / h) would save about $24 a month. The cost is that the DB node could be preempted, so this suits staging only.
* A **1-year committed use** discount would bring each VM to about $0.042 / h, roughly $30 a month.
* Stop both VMs outside the demo, or run `terraform destroy`. The project then costs only for the backup bucket and secrets, under $2 a month.

## Teardown
The environment is removed with `terraform destroy` in `infra/terraform` after grading. The output is in `docs/evidence/`.
