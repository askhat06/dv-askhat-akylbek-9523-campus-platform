#!/usr/bin/env bash
# Rotate the app_rw database password end to end:
#   1. add a new version in GCP Secret Manager (source of truth)
#   2. ALTER ROLE in PostgreSQL (passwordcheck validates the new value)
#   3. sync Secret Manager -> Kubernetes Secret, rolling restart of the app (zero downtime)
# Runs ON the k3s server as root:  sudo /opt/platform/ops/rotate-db-password.sh
set -euo pipefail
[[ $# -eq 0 ]] || { echo "usage: $0" >&2; exit 2; }
# shellcheck disable=SC1091
source /etc/default/platform
export KUBECONFIG PREFIX PROJECT_ID
id="${PREFIX}__${PREFIX}__db-secrets__APP_RW_PASSWORD"

new=""
until [[ "$new" =~ [A-Z] && "$new" =~ [a-z] && "$new" =~ [0-9] ]]; do
  new=$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24 || true)
done
printf '%s' "$new" | gcloud secrets versions add "$id" --project "$PROJECT_ID" --data-file=- >/dev/null
echo "1/3 new version in Secret Manager: $(gcloud secrets versions list "$id" --project "$PROJECT_ID" --limit 1 --format='value(name)')"

printf "ALTER ROLE app_rw PASSWORD '%s';\n" "$new" | \
  kubectl -n "$PREFIX" exec -i statefulset/"$PREFIX"-postgres -- psql -v ON_ERROR_STOP=1 -U postgres -d campus -q
echo "2/3 ALTER ROLE app_rw done"

/usr/local/sbin/sync-secrets.sh >/dev/null
kubectl -n "$PREFIX" rollout restart deployment/"$PREFIX"-app
kubectl -n "$PREFIX" rollout status deployment/"$PREFIX"-app --timeout=180s
echo "3/3 app restarted with the new password"
