#!/usr/bin/env bash
# Generate strong random secrets and add them as versions in GCP Secret Manager.
# Run once from your laptop (gcloud logged in) BEFORE the first deploy.
# Nothing is printed and nothing is written to disk.
#
# Usage: seed-secrets.sh [--force]   (--force adds new versions even if one exists)
set -euo pipefail
PREFIX=dv-askhat-akylbek-9523
PROJECT=${PROJECT_ID:-dv-askhat-akylbek-9523}
force="${1:-}"
[[ -z "$force" || "$force" == "--force" ]] || { echo "usage: $0 [--force]" >&2; exit 2; }

gen() { # $1 length; letters+digits: meets min length 13 and PostgreSQL passwordcheck
  local p
  while :; do
    p=$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c "$1" || true)
    [[ "$p" =~ [A-Z] && "$p" =~ [a-z] && "$p" =~ [0-9] ]] && { printf '%s' "$p"; return; }
  done
}
put() { # <ns>__<secret>__<key> value
  local id="${PREFIX}__$1"
  if [[ "$force" != "--force" ]] && gcloud secrets versions access latest --secret "$id" --project "$PROJECT" >/dev/null 2>&1; then
    echo "keep $id"; return
  fi
  printf '%s' "$2" | gcloud secrets versions add "$id" --project "$PROJECT" --data-file=- >/dev/null
  echo "set  $id"
}

ch_pw=$(gen 24)
ro_pw=$(gen 24)
put "${PREFIX}__app-secrets__SECRET_KEY" "$(gen 48)"
put "${PREFIX}__db-secrets__POSTGRES_PASSWORD" "$(gen 24)"
put "${PREFIX}__db-secrets__ADMIN_PASSWORD" "$(gen 24)"
put "${PREFIX}__db-secrets__APP_RW_PASSWORD" "$(gen 24)"
put "${PREFIX}__db-secrets__APP_RO_PASSWORD" "$ro_pw"
put "${PREFIX}__db-secrets__CLICKHOUSE_PASSWORD" "$ch_pw"
put "${PREFIX}__app-secrets__CLICKHOUSE_URL" "clickhouse://analytics:${ch_pw}@${PREFIX}-clickhouse:8123/campus"
put "monitoring__grafana-admin__admin-user" "admin"
put "monitoring__grafana-admin__admin-password" "$(gen 20)"
put "monitoring__grafana-datasources__APP_RO_PASSWORD" "$ro_pw"
put "monitoring__grafana-datasources__CLICKHOUSE_PASSWORD" "$ch_pw"
