# 0003. Secrets: GCP Secret Manager, synced into Kubernetes Secrets by a timer

* Status: accepted · Date: 2026-12-10

## Context
DB passwords, `SECRET_KEY`, the ClickHouse URL and the Grafana admin password must live in a cloud secret manager,
reach the pods, never appear in git, images, state committed to git or CI logs, and be rotatable.

## Decision
* Terraform creates only the **secret placeholders** (`google_secret_manager_secret`, no versions).
  `ops/seed-secrets.sh` generates random values on the admin's laptop and adds them as versions; nothing is printed.
* Secret id convention: `<prefix>__<namespace>__<k8s-secret>__<key>`.
* `sync-secrets.sh` runs every 2 minutes as a **systemd timer** on the k3s server, authenticated by the VM service
  account (`secretmanager.viewer` to list, `secretAccessor` per secret). It writes values into a mode-700 temp dir and
  applies `kubectl create secret generic --from-file`, so values never appear in argv or logs.
* Pods read secrets as **files** (`DB_PASSWORD_FILE`, `SECRET_KEY_FILE`, `CLICKHOUSE_URL_FILE`), or as env vars for
  the database images.
* **Rotation:** an operator runs `ops/rotate-db-password.sh`. It adds a new version, waits for the node timer to sync
  it into the Kubernetes Secret, runs `ALTER ROLE app_rw` (checked by passwordcheck), and does a zero-downtime
  `rollout restart`. The nodes can only read secrets, so a compromised VM cannot plant a new value.

## Alternatives
* **External Secrets Operator** — the standard choice; skipped to keep cluster memory and moving parts low. The sync
  script does the same job in about 30 lines and is easy to explain.
* Secrets as Terraform variables — would put plaintext values into the state file.

## Consequences
+ No secret in git, images or Terraform state (only the random k3s join token is in the local state, which is never committed).
− Up to 2 minutes delay between a change in Secret Manager and the Kubernetes Secret; pods need a restart to read new files.
