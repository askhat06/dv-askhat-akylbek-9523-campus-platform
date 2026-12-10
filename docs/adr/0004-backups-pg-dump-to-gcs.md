# 0004. Backups: nightly pg_dump to GCS with a 7-day lifecycle

* Status: accepted · Date: 2026-12-10

## Context
Variant: `backup_cron_utc = 0 5 * * *`, `backup_retention_days = 7`. The database is a self-hosted PostgreSQL 18
StatefulSet on a local-path volume of the agent node, so the node disk is a single point of failure.

## Decision
* A Kubernetes **CronJob** (`k8s/db/backup-cronjob.yaml`, `schedule: "0 5 * * *"`, `timeZone: Etc/UTC`) runs
  `ops/backup.sh`: `pg_dump --format=custom` → upload to `gs://dv-askhat-akylbek-9523-backups/postgres/` with the
  GCS JSON API, authenticated by the node service account through the metadata server (no keys).
* The bucket has a **lifecycle rule: delete objects under `postgres/` older than 7 days**, public access prevention and
  uniform bucket-level access.
* **Restore** (`ops/restore.sh`, run by `k8s/jobs/restore-job.yaml`): download the latest (or a named) dump,
  `TRUNCATE` and `pg_restore --data-only`. Schema, ownership (admin) and grants stay as created by the init script.
  Tested: delete all rows → restore → rows back (`docs/evidence/04-backup-restore.txt`).

## Alternatives
* Volume snapshots (PD snapshots) — whole-disk, not application consistent without stopping PostgreSQL, and not portable.
* WAL archiving / pgBackRest for point-in-time recovery — better RPO, more complexity than this project needs.

## Consequences
+ Logical dumps are small, portable and restorable into a fresh cluster after `terraform destroy/apply`.
− RPO is up to 24 hours (one dump a day); a manual backup can be taken before risky changes.
