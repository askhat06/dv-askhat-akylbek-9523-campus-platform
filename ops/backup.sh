#!/usr/bin/env bash
# Dump the PostgreSQL database and upload it to Google Cloud Storage.
# Scheduled by the Kubernetes CronJob k8s/db/backup-cronjob.yaml at 0 5 * * * UTC.
# Old dumps are deleted after 7 days by the bucket lifecycle rule (Terraform).
# Auth: the VM service account via the metadata server (no key files).
#
# Usage: backup.sh      env: PGHOST PGUSER PGPASSWORD PGDATABASE BACKUP_BUCKET
set -euo pipefail

usage() { echo "usage: $0   (env: PGHOST PGUSER PGPASSWORD PGDATABASE BACKUP_BUCKET)" >&2; exit 2; }
[[ "${1:-}" =~ ^(-h|--help)$ ]] && usage
for v in PGHOST PGUSER PGPASSWORD PGDATABASE BACKUP_BUCKET; do
  [[ -n "${!v:-}" ]] || { echo "error: $v is not set" >&2; usage; }
done

token() {
  curl -sf -H 'Metadata-Flavor: Google' \
    http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token | jq -r .access_token
}

ts=$(date -u +%Y%m%dT%H%M%SZ)
key="postgres/${PGDATABASE}-${ts}.dump"
tmp=$(mktemp)
trap 'rm -f -- "$tmp"' EXIT

echo "backup: dumping ${PGDATABASE}@${PGHOST}"
pg_dump --format=custom --no-owner --file="$tmp" "$PGDATABASE"
size=$(wc -c <"$tmp")
[[ "$size" -gt 0 ]] || { echo "error: empty dump" >&2; exit 1; }

echo "backup: uploading ${size} bytes to gs://${BACKUP_BUCKET}/${key}"
curl -sf -X POST -H "Authorization: Bearer $(token)" -H 'Content-Type: application/octet-stream' \
  --data-binary @"$tmp" \
  "https://storage.googleapis.com/upload/storage/v1/b/${BACKUP_BUCKET}/o?uploadType=media&name=${key//\//%2F}" \
  | jq -r '"backup: stored " + .name + " (" + .size + " bytes)"'
echo "backup: OK ${key}"
