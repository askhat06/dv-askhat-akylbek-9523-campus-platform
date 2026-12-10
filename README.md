# Travel grants — `dv-askhat-akylbek-9523` campus platform

CSS4003 DevOps 2 final project ("My Service in Production") by **Askhat Akylbek**.
A small FastAPI service for **travel grant applications** (title, destination, amount)
run the way a real team runs production: on GCP, with Terraform, a 2-node k3s cluster,
a self-hosted PostgreSQL and ClickHouse, Secret Manager, CI security gates, CD with
approval, Prometheus/Grafana, and Fluent Bit shipping logs to Cloud Logging.

| | |
|---|---|
| Live URL (while running) | http://34.170.168.123/ |
| Report evidence | [`docs/evidence/`](docs/evidence/) |
| Decisions | [`docs/adr/`](docs/adr/) |
| Changes | [`CHANGELOG.md`](CHANGELOG.md) |
| Demo video | see the report (link added after recording) |

## My variant

| Field | Value | Applied in |
|---|---|---|
| theme | Travel grants | `APP_NAME`, `destination`/`amount_usd` fields ([app/main.py](app/main.py)) |
| resource_prefix | `dv-askhat-akylbek-9523` | every GCP and Kubernetes name ([infra/terraform](infra/terraform), [k8s](k8s)) |
| vpc_cidr | `10.95.0.0/16` | [variables.tf](infra/terraform/variables.tf): public `10.95.1.0/24`, private `10.95.2.0/24` |
| db_engine | postgresql | [k8s/db/postgres.yaml](k8s/db/postgres.yaml) (PostgreSQL 18 StatefulSet) |
| clickhouse_required | yes | [k8s/db/clickhouse.yaml](k8s/db/clickhouse.yaml), events written by the app |
| cluster | k3s-2-nodes | server + agent VMs ([compute.tf](infra/terraform/compute.tf)) |
| logging_stack | cloud-logging-fluentbit | [k8s/platform/fluent-bit.yaml](k8s/platform/fluent-bit.yaml) |
| password_min_length | 13 | `passwordcheck.min_password_length=13` in PostgreSQL, `PASSWORD_MIN_LENGTH=13` in the app and CI |
| password_require_symbol | no | `PASSWORD_REQUIRE_SYMBOL=no` ([configmap](k8s/app/configmap.yaml), [CI gate](ops/check-password-policy.sh)) |
| hpa_cpu_target | 50 | [k8s/app/hpa.yaml](k8s/app/hpa.yaml) |
| alert_error_rate_pct | 1 | `HighErrorRate` in [alerts.yaml](k8s/monitoring/alerts.yaml) |
| alert_p95_ms | 700 | `HighLatencyP95` in [alerts.yaml](k8s/monitoring/alerts.yaml) |
| backup_cron_utc | `0 5 * * *` | [backup-cronjob.yaml](k8s/db/backup-cronjob.yaml) |
| backup_retention_days | 7 | GCS lifecycle rule in [storage.tf](infra/terraform/storage.tf) |

## Architecture

```mermaid
flowchart LR
  user((Users)) -->|HTTP 80/443| ing
  dev((Admin)) -->|6443 from admin IP only| srv
  dev -.->|SSH only via IAP| srv
  subgraph GCP project dv-askhat-akylbek-9523 / us-central1
    subgraph VPC["VPC dv-askhat-akylbek-9523-vpc 10.95.0.0/16"]
      subgraph PUB["public subnet 10.95.1.0/24"]
        srv["k3s server VM (external IP)<br/>Traefik ingress, app pods,<br/>Prometheus, Grafana, Alertmanager"]
        ing[Traefik Ingress] --> app1[app pod]
      end
      subgraph PRIV["private subnet 10.95.2.0/24 (no external IPs)"]
        agt["k3s agent VM<br/>PostgreSQL 18 StatefulSet + PVC<br/>ClickHouse StatefulSet<br/>app pods, backup CronJob"]
      end
      srv <-->|k3s cluster traffic| agt
      agt -->|egress only| nat[Cloud NAT]
    end
    ar[(Artifact Registry<br/>SHA + semver tags)]
    sm[(Secret Manager)]
    gcs[(GCS backups<br/>7-day lifecycle)]
    cl[(Cloud Logging<br/>bucket, 7 days)]
  end
  gha[GitHub Actions] -->|WIF, no keys| ar
  gha -->|IAP SSH + OS Login: deploy.sh| srv
  sm -->|sync timer -> k8s Secrets| srv
  agt -->|pg_dump| gcs
  srv & agt -->|Fluent Bit| cl
```

* **Public:** only the k3s server's external IP, ports 80/443 (Traefik). 6443 is open to the admin IP only, SSH only through IAP.
* **Private:** the agent VM has no external IP. PostgreSQL and ClickHouse are pinned to it (`nodeSelector: role=db`) and exposed only as ClusterIP services.
* **Identity:** both VMs run as the `dv-askhat-9523-node` service account (metadata server). There are no key files on VMs, in pods or in GitHub. CI uses Workload Identity Federation.

## Repository layout

```
app/, tests/            FastAPI service (from the template + travel-grant fields, symbol policy switch)
infra/terraform/        all GCP resources (network, VMs, NAT, firewall, AR, GCS, Secret Manager, WIF, logging)
k8s/app/                Deployment, Service, Ingress, HPA, PDB, ConfigMap (Kustomize)
k8s/db/                 PostgreSQL + roles init, postgres-exporter, ClickHouse, backup CronJob
k8s/platform/           kube-prometheus-stack and Fluent Bit (k3s HelmChart CRs)
k8s/monitoring/         ServiceMonitors, PrometheusRule (alerts), Grafana dashboard JSON
k8s/jobs/               one-off restore Job
ops/                    backup, restore, healthcheck, deploy, secret seed/rotation, load, CI helpers
ops/node/               Secret Manager -> k8s sync, Artifact Registry pull secret (systemd timers)
.github/workflows/      ci (gates), cd (main), release (tags, prod approval), rollback
docs/adr/, docs/evidence/
```

## Deploy from zero

Prerequisites: `gcloud` logged in to a project with billing, Terraform >= 1.6, `kubectl`.

```bash
# 1. infrastructure (about 3 minutes); VMs bootstrap k3s with their startup scripts
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars      # set admin_cidr = "<your-ip>/32"
terraform init && terraform apply
# 2. secrets: random values go straight into Secret Manager (nothing printed or saved)
bash ../../ops/seed-secrets.sh
# 3. GitHub repo variables from the outputs, then environments `staging` and `prod` (required reviewer)
terraform output -raw wif_provider     # -> variable GCP_WIF_PROVIDER
terraform output -raw ci_service_account  # -> variable GCP_SA
# 4. push to main: the cd workflow builds, pushes <sha> to Artifact Registry and runs ops/deploy.sh
```

kubectl from your laptop:

```bash
gcloud compute ssh dv-askhat-akylbek-9523-k3s-server --zone us-central1-a --tunnel-through-iap \
  --command 'sudo cat /etc/rancher/k3s/k3s.yaml' | sed "s/127.0.0.1/$(terraform output -raw server_public_ip)/" > ~/.kube/dv-askhat.yaml
export KUBECONFIG=~/.kube/dv-askhat.yaml
```

Grafana and Prometheus are not public:
`kubectl -n monitoring port-forward svc/dv-askhat-akylbek-9523-monitoring-grafana 3000:80` → http://localhost:3000
(admin password is in Secret Manager: `dv-askhat-akylbek-9523__monitoring__grafana-admin__admin-password`).

## Release and rollback

* **Release:** `git tag v1.2.0 && git push origin v1.2.0` → `release` workflow adds the semver tag to the
  already-built SHA image, creates the GitHub Release and waits for approval of the `prod` environment before deploying.
* **Rollback (one workflow run):** Actions → `rollback` → *Run workflow* with a previous tag (e.g. `v1.1.0`).
* **Rollback (one command, on the cluster):** `kubectl -n dv-askhat-akylbek-9523 rollout undo deploy/dv-askhat-akylbek-9523-app`
* Images are immutable (`immutable_tags = true`) and `latest` is never deployed (`deploy.sh` refuses it).

## Operations

| Task | Command |
|---|---|
| Health check | `ops/healthcheck.sh http://34.170.168.123` |
| Backup now | `kubectl -n dv-askhat-akylbek-9523 create job --from=cronjob/dv-askhat-akylbek-9523-pg-backup manual-$(date +%s)` |
| Restore latest | `kubectl create -f k8s/jobs/restore-job.yaml` |
| Rotate DB password | from your machine: `PROJECT_ID=dv-askhat-akylbek-9523 PREFIX=dv-askhat-akylbek-9523 ops/rotate-db-password.sh` |
| Load test (HPA) | `ops/load.sh http://34.170.168.123 120 40` |

### Troubleshooting: the app is down

```bash
ops/healthcheck.sh http://<ip>                                  # which check fails: healthz, readyz, api?
kubectl -n dv-askhat-akylbek-9523 get pods -o wide               # CrashLoop? Pending? which node?
kubectl -n dv-askhat-akylbek-9523 describe pod <pod>             # events: image pull, probes, OOMKilled
kubectl -n dv-askhat-akylbek-9523 logs deploy/dv-askhat-akylbek-9523-app --tail=50
curl -s http://<ip>/readyz                                       # {"checks":{"db":false}} -> look at postgres
kubectl -n dv-askhat-akylbek-9523 logs dv-askhat-akylbek-9523-postgres-0
kubectl get nodes; kubectl top nodes                             # node NotReady / memory pressure
# on a node (IAP SSH): gcloud compute ssh dv-askhat-akylbek-9523-k3s-server --tunnel-through-iap
sudo systemctl status k3s; sudo journalctl -u k3s --since "15 min ago"
sudo ss -tlnp | grep -E ':80|:443|:6443'                         # is Traefik/k3s listening?
sudo journalctl -u sync-secrets --since "10 min ago"            # secrets not synced?
```

Logs of all pods: Cloud Logging → Log Explorer, e.g. `jsonPayload.request_id="<id from the x-request-id header>"`.

## Cost and teardown

`terraform destroy` removes everything (buckets have `force_destroy`). Estimate and teardown proof are in the report.

## Local development

```bash
cp .env.example .env && docker compose up --build     # app + PostgreSQL
make venv && make test && make lint
```
