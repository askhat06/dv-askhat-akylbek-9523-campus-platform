# Changelog

All notable changes to this project. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
versions follow [Semantic Versioning](https://semver.org/). Each version is a git tag, a GitHub Release and an
image tag in Artifact Registry.

## [1.0.0] - 2026-12-10
### Added
- README with architecture diagram, deploy-from-zero, release/rollback and troubleshooting sections.
- ADRs 0001–0004: k3s on two VMs, Fluent Bit to Cloud Logging, Secret Manager sync, pg_dump backups to GCS.
- Report evidence in `docs/evidence/` (cluster, DB roles and policy, backup/restore, ClickHouse, network, HPA, node drill, alerts, logs).
- Traefik runs 2 replicas with a PodDisruptionBudget so the ingress survives a node drain.

## [0.2.0] - 2026-12-10
### Added
- CI security gates on every PR: gitleaks (full history), Trivy image scan and Trivy IaC scan (HIGH/CRITICAL fail),
  pip-audit, password-policy job (variant: 13 chars, symbol not required), shellcheck.
- CD on `main`: build, push the git SHA tag to Artifact Registry, deploy to k3s through IAP SSH (OS Login).
- Release workflow on `v*` tags with the `prod` environment (required reviewer) and a rollback workflow.
- GitHub Actions authenticates with Workload Identity Federation: no long-lived keys in GitHub.

## [0.1.0] - 2026-12-10
### Added
- Travel grants theme: `destination` and `amount_usd` fields; `APP_NAME=Travel grants`.
- Password policy switch `PASSWORD_REQUIRE_SYMBOL` (variant: `no`), min length 13.
- Terraform for GCP: VPC `10.95.0.0/16` (public/private subnets), Cloud NAT, firewall, 2 k3s VMs with a service
  account, Artifact Registry (immutable tags), GCS buckets (7-day backup lifecycle), Secret Manager placeholders,
  Cloud Logging bucket (7 days), Workload Identity Federation.
- Kubernetes manifests: app (2 replicas, probes, limits, HPA 50%, PDB, Ingress), PostgreSQL 18 with passwordcheck
  and admin/app_rw/app_ro roles, ClickHouse, postgres-exporter, backup CronJob `0 5 * * *` UTC, restore Job.
- Monitoring: kube-prometheus-stack, alert rules (5xx > 1 %, p95 > 700 ms, DB down, restarts, replicas), Grafana dashboard.
- Logging: Fluent Bit DaemonSet shipping pod logs to Cloud Logging.
- Ops scripts with `set -euo pipefail`: backup, restore, healthcheck, deploy, secret seed/sync/rotation, load test.

[1.0.0]: https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/compare/v0.2.0...v1.0.0
[0.2.0]: https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/releases/tag/v0.1.0
