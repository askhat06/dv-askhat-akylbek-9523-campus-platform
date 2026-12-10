# CSS4003 · Final Project Report: Travel grants

| | |
|---|---|
| Student | Askhat Akylbek, S23068429 |
| Repository | https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform |
| Final commit / tag | `final` → ⏳ SHA |
| Track | GCP (own project `dv-askhat-akylbek-9523`, us-central1) |
| Demo video | ⏳ link |
| Live URL (if still running) | http://34.170.168.123 |

Every piece of evidence is a text file in [`docs/evidence/`](../docs/evidence), captured from the live system on 2026-12-10.
Below, `E/NN` means `docs/evidence/NN-*.txt`.

## 0. My variant

| Field | My value | Where it is applied |
|---|---|---|
| theme | Travel grants | `app/config.py` (APP_NAME), `app/main.py` (destination, amount_usd), `k8s/app/configmap.yaml` |
| resource_prefix | dv-askhat-akylbek-9523 | `infra/terraform/variables.tf`, namespace and all resource names |
| vpc_cidr | 10.95.0.0/16 | `infra/terraform/variables.tf`, `network.tf`; E/07 |
| db_engine | postgresql | `k8s/db/postgres.yaml` (PostgreSQL 18.1 StatefulSet); E/03 |
| clickhouse_required | yes | `k8s/db/clickhouse.yaml`; E/05 |
| cluster | k3s-2-nodes | `infra/terraform/compute.tf`, `templates/*.tftpl`; E/02, E/15 |
| logging_stack | cloud-logging-fluentbit | `k8s/platform/fluent-bit.yaml`, `storage.tf` (log bucket and sink); E/10 |
| password_min_length | 13 | `k8s/db/postgres.yaml` (`passwordcheck.min_password_length=13`), `k8s/app/configmap.yaml`; E/03, E/06 |
| password_require_symbol | no | `PASSWORD_REQUIRE_SYMBOL=no` in `k8s/app/configmap.yaml`, `app/security.py`; E/06 |
| hpa_cpu_target | 50 | `k8s/app/hpa.yaml`; E/08 |
| alert_error_rate_pct | 1 | `k8s/monitoring/alerts.yaml` (HighErrorRate > 1); E/11, E/16 |
| alert_p95_ms | 700 | `k8s/monitoring/alerts.yaml` (HighLatencyP95 > 700); E/16 |
| backup_cron_utc | 0 5 * * * | `k8s/db/backup-cronjob.yaml` (`timeZone: Etc/UTC`); E/04, E/15 |
| backup_retention_days | 7 | `infra/terraform/storage.tf` (GCS lifecycle, age 7 on `postgres/`); E/04 |

## 1. Architecture

```mermaid
flowchart LR
  U[Users] -->|HTTP 80| FW{{GCP firewall allow-web}}
  subgraph VPC["VPC 10.95.0.0/16"]
    subgraph PUB["public subnet 10.95.1.0/24"]
      S["k3s server VM (external IP)<br/>Traefik ingress, app pods,<br/>Prometheus, Grafana, Fluent Bit"]
    end
    subgraph PRIV["private subnet 10.95.2.0/24, no external IP"]
      A["k3s agent VM, role=db<br/>PostgreSQL 18, ClickHouse,<br/>app pods, Fluent Bit"]
    end
    S <-->|cluster traffic| A
  end
  FW --> S
  A -->|egress only| NAT[Cloud NAT]
  GH[GitHub Actions] -->|WIF, no keys| AR[(Artifact Registry)]
  GH -->|IAP SSH: deploy.sh| S
  S & A -->|pull| AR
  S -->|sync timer| SM[(Secret Manager)]
  A -->|pg_dump CronJob| GCS[(GCS backups, 7 days)]
  S & A -->|Fluent Bit| CL[(Cloud Logging, 7 days)]
```

Only the k3s server has a public IP, and only ports 80/443 are open to the world. The Kubernetes API (6443) is open to my IP only, and SSH works only through IAP. The databases run on the agent VM in the private subnet. That VM has no external IP and reaches the internet only through Cloud NAT. Both VMs use one service account through the metadata server, so no keys exist anywhere. CI also has no keys, because it authenticates with Workload Identity Federation. Secrets live in Secret Manager, backups go to GCS, and logs go to Cloud Logging. Monitoring (kube-prometheus-stack) runs inside the cluster.

![The app at http://34.170.168.123 serving v1.0.0](screenshots/app-home.png)
*The app at http://34.170.168.123 serving v1.0.0*


![OpenAPI docs of the Travel grants API](screenshots/app-docs.png)
*OpenAPI docs of the Travel grants API*


## 2. Linux operations

* Scripts: [`ops/backup.sh`](../ops/backup.sh), [`ops/restore.sh`](../ops/restore.sh), [`ops/healthcheck.sh`](../ops/healthcheck.sh), [`ops/deploy.sh`](../ops/deploy.sh), [`ops/rotate-db-password.sh`](../ops/rotate-db-password.sh), [`ops/node/sync-secrets.sh`](../ops/node/sync-secrets.sh). All pass shellcheck in CI and use `set -euo pipefail`.
* Schedule (`0 5 * * *` UTC): [`k8s/db/backup-cronjob.yaml`](../k8s/db/backup-cronjob.yaml). A manual run from the CronJob is in E/04 and E/15 (`SCHEDULE 0 5 * * *  TIMEZONE Etc/UTC`).
* Node timers (systemd): the secret sync runs every 2 minutes and the registry pull-secret refresh every 30 minutes. Both are installed by the startup script.
* VM bootstrap: [`infra/terraform/templates/server.sh.tftpl`](../infra/terraform/templates/server.sh.tftpl) and [`agent.sh.tftpl`](../infra/terraform/templates/agent.sh.tftpl). They install k3s v1.34.3, read the join token from Secret Manager and install the timers.
* Evidence: `backup: OK postgres/campus-20261210T122130Z.dump`, and `restore: OK, rows now: 4` (E/04).

## 3. Git workflow

* Branch protection: ruleset "Protect Main" on `refs/heads/main`, active, no bypass actors: PR required (0 approvals, solo author), force push blocked (`non_fast_forward`), deletion blocked, and 6 required status checks (lint-test, gitleaks, pip-audit, IaC, image + Trivy, password policy). The ruleset JSON from the API is in E/21.
* PRs: [12 merged PRs](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/pulls?q=is%3Apr+is%3Amerged) (#2 to #24, list in E/21), each closing an issue, with conventional commit titles, merged through the UI after the required checks passed.

![Merged pull requests](screenshots/gh-prs-merged.png)
*Merged pull requests*

* Releases: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/releases](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/releases) v0.1.0, v0.2.0, v1.0.0, plus [`CHANGELOG.md`](../CHANGELOG.md). Each tag is also an image tag in Artifact Registry.

![GitHub Releases v0.1.0, v0.2.0, v1.0.0](screenshots/gh-releases.png)
*GitHub Releases v0.1.0, v0.2.0, v1.0.0*

* gitleaks on full history: the `secrets (gitleaks, full history)` job in [`ci.yml`](../.github/workflows/ci.yml) is green. A local run gives `no leaks found`. Example run on main: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48550118015](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48550118015).

## 4. Cloud & network

* VPC `dv-askhat-akylbek-9523-vpc`: public 10.95.1.0/24 and private 10.95.2.0/24 (E/07). `terraform plan` after apply shows `No changes` (E/13).
* Firewall rules (everything else is denied by the implied deny-ingress rule):

| Rule | Source | Port | Why |
|---|---|---|---|
| allow-web | 0.0.0.0/0 | tcp 80, 443 | public ingress (Traefik) on the server only |
| allow-kubeapi-admin | my IP /32 | tcp 6443 | kubectl from my laptop only |
| allow-iap-ssh | 35.235.240.0/20 | tcp 22 | SSH only through IAP (no open SSH) |
| allow-cluster | VM tags server, agent | all | k3s node to node (flannel, kubelet) |

* DB not public: `nc -vz 34.170.168.123 5432` times out. The agent has no external IP. The Postgres Service is a headless ClusterIP (E/07).
* No keys on VMs: `gcloud auth list` on a node shows `dv-askhat-9523-node@…` from the metadata server, and there are no key files (E/07).

## 5. Docker & registry

* [Dockerfile](../Dockerfile): multi-stage build on python:3.12-slim, non-root user. Image size 487 MB. Runs as `uid=10001(app) gid=10001(app)` (E/14). The root filesystem is read-only in Kubernetes.
* Registry: Artifact Registry `us-central1-docker.pkg.dev/dv-askhat-akylbek-9523/dv-askhat-akylbek-9523/campus-app`, with immutable tags and a keep-30 cleanup policy. CI pushes the 7-character git SHA on main (for example `df9ae52`) and adds `vX.Y.Z` on tags (E/14). The listing shows `896918b,v0.1.0`, `df9ae52,v0.2.0` and `592e4e9,v1.0.0` on the same digests.

## 6. Orchestration (cluster)

* Cluster: two nodes, `server` (control plane, 10.95.1.2) and `agent` (10.95.2.2), both k3s v1.34.3 on Debian 12 (E/15).
* Manifests: [`k8s/`](../k8s), built with Kustomize (app, db, jobs, platform, monitoring).
* `kubectl get deploy,sts,svc,ingress,hpa,pdb,pvc,cronjob`: E/15.
* Probes and limits: readiness `/readyz` (checks DB and storage), liveness `/healthz`. Requests 100m/128Mi, limits 500m/384Mi. `runAsNonRoot`, `readOnlyRootFilesystem`, all capabilities dropped (E/15).
* HPA at 50%: under `ops/load.sh` the CPU went from 4% to 270% and the deployment scaled from 2 to 6 replicas, with `requests ok=336 failed=0` (E/08).
* Node failure drill: drained the server node under load. The first try lost 14 of 169 requests because Traefik had one replica. After the fix (2 Traefik replicas, a PDB, anti-affinity in [`traefik-config.yaml`](../k8s/platform/traefik-config.yaml)) the result was `requests ok=277 failed=0` (E/09).
* Rolling update with zero errors: two CD deploys in a row (129a101, then df9ae52) under `ops/load.sh` with 3 clients for 420 s gave `requests ok=963 failed=0` (E/18). The Deployment uses `maxUnavailable: 0` and readiness probes. Rollback: see section 12.

![CD run on main: build, push, deploy through IAP SSH](screenshots/gh-cd-run.png)
*CD run on main: build, push, deploy through IAP SSH*


## 7. Database: roles, policy, backups

* Engine: PostgreSQL 18.1, a self-hosted StatefulSet pinned to the private agent node with a local-path PV of 3 Gi.
* Roles and grants: [`k8s/db/init/10-roles.sh`](../k8s/db/init/10-roles.sh). `admin` owns the tables, `app_rw` has DML only, `app_ro` has SELECT only. `app_ro` INSERT fails with `permission denied for table items`, and `app_rw` DROP fails with `must be owner of table items` (E/03).
* Password policy in the DB: `shared_preload_libraries=passwordcheck`, `passwordcheck.min_password_length=13`. A 10-character password fails with `password is too short` (E/03). No symbol is required, matching the variant.
* Policy via `/api/admin/check-password`: a 10-character password gives `ok:false, min_length:false`, a 13-character password without a symbol gives `ok:true` (E/06).
* Backups in object storage: `gs://dv-askhat-akylbek-9523-backups/postgres/campus-20261210T122130Z.dump`. Retention of 7 days comes from a lifecycle rule `Delete, age 7, prefix postgres/` (E/04).
* **Restore test**: 4 rows, then `DELETE 4`, then the restore Job, then 4 rows again, and the app serves them (E/04).
* ClickHouse: the app writes one event per write to `campus.events`. A query by hour and action returns `create 4` (E/05). There is also a Grafana panel in the dashboard.

## 8. Secret management

* Where secrets live: GCP Secret Manager, 12 secrets named `<prefix>__<namespace>__<secret>__<key>`. Values are never printed (E/17).
* How they reach pods: a systemd timer on the server (every 2 minutes, authenticated by the VM service account) turns them into Kubernetes Secrets. The app reads them as files (`*_FILE`). See ADR 0003.
* Rotation: the `app_rw` password was rotated under load with [`ops/rotate-db-password.sh`](../ops/rotate-db-password.sh). Steps: new version 2, then sync, then `ALTER ROLE`, then a rolling restart. Result: `requests ok=455 failed=0`. The old version 1 now fails with `password authentication failed`, and version 2 logs in (E/12).
* Proof nothing is in git or images: gitleaks over the full history is clean. The image contains no `.env` (see `.dockerignore`), and Trivy also scans the image for secrets. Run: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48550118015](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48550118015).

## 9. Security checks (CI gates)

| Gate | Tool | Workflow file | Blocking? |
|---|---|---|---|
| Secrets | gitleaks v8.30.1, full history | `.github/workflows/ci.yml` | yes |
| Image | Trivy 0.76.2 (HIGH, CRITICAL, fixed only) | `.github/workflows/ci.yml` | yes |
| Dependencies | pip-audit 2.9.0 | `.github/workflows/ci.yml` | yes |
| IaC | trivy config (Terraform and k8s) | `.github/workflows/ci.yml` | yes |
| Password policy | the built image is started with the variant policy and `/api/admin/check-password` must reject 12 chars and accept 13 without a symbol | `.github/workflows/ci.yml` | yes |

* A PR blocked by a gate and its fix: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/pull/22](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/pull/22). `requests==2.31.0` led pip-audit to report `Found 3 known vulnerabilities` (PYSEC-2026-1872, -1873, -2275), and the PR showed `mergeStateStatus=BLOCKED`. The fix upgraded to 2.34.2: all 6 checks pass and the status is `CLEAN` (E/19).

![PR #22 run: pip-audit failed, so the required check blocked the merge](screenshots/gh-pr22-blocked-run.png)
*PR #22 run: pip-audit failed, so the required check blocked the merge*


![PR #22 after the fix: all checks green, merged](screenshots/gh-pr22.png)
*PR #22 after the fix: all checks green, merged*

* Accepted exceptions ([`.trivyignore.yaml`](../.trivyignore.yaml), each with a reason): GCP-0031 (the server needs a public IP, since it is the ingress); KSV-0109 (ConfigMap key names look like secrets, but values are file paths); KSV-0014 (Postgres and ClickHouse need a writable root filesystem); KSV-0118 (the default security context on DB images).

## 10. Monitoring

* Prometheus targets: all `up`. That covers the app (2), postgres-exporter, kube-state-metrics, node-exporter (2), kubelet, apiserver, coredns, Grafana and Alertmanager (E/16).

![Prometheus target health: everything up](screenshots/prometheus-targets.png)
*Prometheus target health: everything up*

* Grafana dashboard JSON: [`k8s/monitoring/dashboards/travel-grants.json`](../k8s/monitoring/dashboards/travel-grants.json) (RPS, 5xx %, p95, pods, CPU, Postgres, ClickHouse events).

![Grafana dashboard "Travel grants" (healthy)](screenshots/grafana-dashboard.png)
*Grafana dashboard "Travel grants" (healthy)*

* Alert rules: HighErrorRate > 1%, HighLatencyP95 > 700 ms, PostgresDown, AppNotEnoughReplicas, AppPodRestarting ([`alerts.yaml`](../k8s/monitoring/alerts.yaml); E/16).

![Custom rule group during the drill: HighErrorRate, PostgresDown, AppNotEnoughReplicas firing](screenshots/prometheus-alerts.png)
*Custom rule group during the drill: HighErrorRate, PostgresDown, AppNotEnoughReplicas firing*

* Alert fired on purpose: I scaled Postgres to 0 at 12:35:33 UTC under traffic (repeated at 15:25 UTC for the screenshots). Three alerts fired: PostgresDown, then HighErrorRate (`5xx error rate is 47.75% (> 1%)`), then AppNotEnoughReplicas, all active in Alertmanager. After Postgres was scaled back, they resolved (E/11).

![Grafana alert list: three alerts firing while PostgreSQL was stopped](screenshots/grafana-alert-firing.png)
*Grafana alert list: three alerts firing while PostgreSQL was stopped*


![The dashboard during the drill: pg_up 0, 0 replicas available, 5xx rate up](screenshots/grafana-dashboard-incident.png)
*The dashboard during the drill: pg_up 0, 0 replicas available, 5xx rate up*


## 11. Logging

* Stack: Fluent Bit DaemonSet, `stackdriver` output to Cloud Logging (`k8s_container`, cluster `dv-askhat-akylbek-9523-k3s`). A sink routes the logs to the bucket `dv-askhat-akylbek-9523-k8s` with `retentionDays: 7` (E/10; ADR 0002).
* Query tracing one `request_id`: `jsonPayload.request_id="demo-173107-askhat"` returns the GET and the PUT on `/api/items/1` from pod `…-8cj9s`, with status and duration (E/10).

## 12. CI/CD

* Workflows: [`ci.yml`](../.github/workflows/ci.yml) (PR and main gates), [`cd.yml`](../.github/workflows/cd.yml) (main: build `sha-…`, push, deploy to staging), [`release.yml`](../.github/workflows/release.yml) (tag `v*`: build `vX.Y.Z`, then a `prod` environment that needs my approval, then deploy and a GitHub Release), [`rollback.yml`](../.github/workflows/rollback.yml).
* A PR run: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48552882593](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48552882593). A main deploy run: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48553165943](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48553165943). A tag release run approved by askhat06 for `prod`: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48554342103](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48554342103) (v0.1.0), after which `/info` showed `version: v0.1.0, git_sha: 896918b`. v1.0.0: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48570025987](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48570025987), which brought prod back to `v1.0.0 / 592e4e9` after the rollback (E/20).

![Actions: CI on PRs and main, CD, releases, rollback](screenshots/gh-actions.png)
*Actions: CI on PRs and main, CD, releases, rollback*


![Release v1.0.0: publish, then deploy-prod approved by askhat06](screenshots/gh-release-run-approval.png)
*Release v1.0.0: publish, then deploy-prod approved by askhat06*

* Rollback: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48559834706](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48559834706), `rollback.yml` with `tag=v0.1.0`, approved for `prod`. `/info` went from `v0.2.0 / df9ae52` to `v0.1.0 / 896918b`, and the load during it gave `requests ok=1375 failed=0` (E/20). v0.2.0 release run: [https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48556756367](https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/actions/runs/48556756367).

![rollback.yml run with tag=v0.1.0, approved for prod](screenshots/gh-rollback-run.png)
*rollback.yml run with tag=v0.1.0, approved for prod*

* Cloud auth from CI: Workload Identity Federation (OIDC). The pool `dv-askhat-9523-github` only accepts tokens from the repository `askhat06/dv-askhat-akylbek-9523-campus-platform` and impersonates `dv-askhat-9523-ci@…`, which can push to the registry and SSH through IAP. No JSON keys exist.

## 13. Infrastructure as code

* Terraform layout: [`infra/terraform/`](../infra/terraform): `network.tf`, `compute.tf`, `iam.tf`, `storage.tf` (registry, buckets, logging, secrets), `templates/`, `variables.tf`, `outputs.tf`. It creates 61 resources.
* Clean plan after apply: `No changes. Your infrastructure matches the configuration.`, exit code 0 (E/13).
* Destroy and apply from zero: the first apply was from an empty project (E/01). ⏳ final destroy output.
* Where state lives: in the local file `infra/terraform/terraform.tfstate` on my laptop. It is gitignored and was never committed (checked by gitleaks). A GCS backend is prepared in `versions.tf` as a comment.

## 14. Decisions (ADRs)

| # | Decision | Alternatives considered | Why |
|---|---|---|---|
| [0001](adr/0001-k3s-on-two-gce-vms.md) | k3s on two e2-standard-2 VMs; DB node private | GKE; one node; kind locally | the variant asks for k3s with 2 nodes; cheap; a real node drill |
| [0002](adr/0002-logging-fluent-bit-cloud-logging.md) | Fluent Bit to Cloud Logging, 7-day bucket | Loki; Ops Agent | the variant's logging stack; K8s metadata; within the free tier |
| [0003](adr/0003-secrets-secret-manager-sync.md) | Secret Manager plus a node sync timer, secrets as files | External Secrets Operator; TF variables | no secrets in git or state; few moving parts; rotatable |
| [0004](adr/0004-backups-pg-dump-to-gcs.md) | nightly pg_dump to GCS, 7-day lifecycle | PD snapshots; WAL/pgBackRest | portable, consistent, survives destroy/apply |

## 15. Cost and teardown

* Monthly estimate: about $110 a month on demand, mostly the two e2-standard-2 VMs. Details and savings are in [`docs/cost.md`](cost.md), checked with the [GCP Pricing Calculator](https://cloud.google.com/products/calculator).
* What I destroyed and when: ⏳ `terraform destroy` output.

## 16. Reflection

* **Hardest part:** zero-downtime behaviour on a two-node k3s. The first node drill dropped 14 requests even though the app had a PDB, because the ingress controller (k3s's built-in Traefik) ran as a single replica on the drained node. I added a `HelmChartConfig` with 2 replicas and a PDB. A *required* anti-affinity then deadlocked the rolling update, because there were only two nodes and the drained one was unschedulable. I switched to *preferred*, and the drill went to 0 failures out of 277. Smaller lessons: CRLF line endings from Windows broke the bash startup scripts (fixed with `.gitattributes`), and `bucket.exists()` needed `storage.buckets.get` (fixed with the `legacyBucketReader` role on the bucket).
* **Next with more time:** move Terraform state to a GCS backend with locking; replace the sync timer with External Secrets Operator; add WAL archiving for point-in-time recovery; make the control plane highly available (3 servers); send alerts to Telegram or email through Alertmanager.
