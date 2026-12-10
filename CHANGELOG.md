# Changelog

All notable changes to this project. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
versions follow [Semantic Versioning](https://semver.org/). Each version is a git tag, a GitHub Release and an
image tag in Artifact Registry.

## [1.0.0] - 2026-12-10
### Added
- Evidence for CD rolling updates under load (963 requests, 0 failed), the PR blocked by pip-audit, alerts fired on
  purpose, secret rotation, Terraform plan, registry, cluster resources, Prometheus targets.
- Final report (`docs/report.md`), cost estimate (`docs/cost.md`) and demo video script.

## [0.2.0] - 2026-12-10
### Fixed
- CD: the server image had no git, so the first deploy failed with `git: command not found`; deploy.sh and the
  startup script now install it (#20).
- Dependencies: requests upgraded to 2.34.2 after the pip-audit gate blocked 2.31.0 (PYSEC-2026-1872, -1873, -2275) (#22).
### Changed
- `main` ruleset requires all six CI checks (lint-test, gitleaks, pip-audit, IaC, image + Trivy, password policy).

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
- CI gates on every PR: gitleaks (full history), Trivy image and IaC scans, pip-audit, password policy, shellcheck.
- CD on `main` (git SHA image tag, deploy through IAP SSH), release workflow on `v*` tags with the `prod`
  environment (required reviewer), rollback workflow; GitHub Actions authenticates with Workload Identity Federation.
- Traefik with 2 replicas and a PodDisruptionBudget so the ingress survives a node drain.

[1.0.0]: https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/compare/v0.2.0...v1.0.0
[0.2.0]: https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/askhat06/dv-askhat-akylbek-9523-campus-platform/releases/tag/v0.1.0
