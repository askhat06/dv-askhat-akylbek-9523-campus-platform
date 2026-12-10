#!/usr/bin/env bash
# Restore the PostgreSQL database from a dump in Google Cloud Storage.
#
# Usage: restore.sh latest | <object>     e.g. restore.sh postgres/campus-20261210T050000Z.dump
# Env:   PGHOST PGUSER PGPASSWORD PGDATABASE BACKUP_BUCKET
set -euo pipefail

usage() { echo "usage: $0 latest|<object>   (env: PGHOST PGUSER PGPASSWORD PGDATABASE BACKUP_BUCKET)" >&2; exit 2; }
[[ $# -eq 1 ]] || usage
[[ "$1" =~ ^(-h|--help)$ ]] && usage
for v in PGHOST PGUSER PGPASSWORD PGDATABASE BACKUP_BUCKET; do
  [[ -n "${!v:-}" ]] || { echo "error: $v is not set" >&2; usage; }
done

token() {
  curl -sf -H 'Metadata-Flavor: Google' \
    http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token | jq -r .access_token
}
api="https://storage.googleapis.com/storage/v1/b/${BACKUP_BUCKET}/o"

key="$1"
if [[ "$key" == "latest" ]]; then
  key=$(curl -sf -H "Authorization: Bearer $(token)" "${api}?prefix=postgres%2F" \
        | jq -r '[.items // [] | .[] | .name] | sort | last // empty')
  [[ -n "$key" ]] || { echo "error: no backups in gs://${BACKUP_BUCKET}/postgres/" >&2; exit 1; }
fi

tmp=$(mktemp)
trap 'rm -f -- "$tmp"' EXIT
echo "restore: downloading gs://${BACKUP_BUCKET}/${key}"
curl -sf -H "Authorization: Bearer $(token)" -o "$tmp" "${api}/${key//\//%2F}?alt=media"
[[ -s "$tmp" ]] || { echo "error: empty download" >&2; exit 1; }

echo "restore: restoring data into ${PGDATABASE}@${PGHOST} (schema, owner and grants stay)"
psql -v ON_ERROR_STOP=1 -q -c "TRUNCATE items RESTART IDENTITY;"
pg_restore --data-only --no-owner --disable-triggers --exit-on-error --dbname="$PGDATABASE" "$tmp"
echo "restore: OK, rows now: $(psql -tAc 'SELECT count(*) FROM items;')"
