#!/usr/bin/env bash
# Rotate the app_rw database password end to end, from an operator workstation
# (gcloud signed in as a project operator, KUBECONFIG pointing at the cluster):
#   1. add a new version in GCP Secret Manager (source of truth)
#   2. wait until the node timer syncs it into the Kubernetes Secret (every 2 min)
#   3. ALTER ROLE in PostgreSQL (passwordcheck validates the new value)
#   4. rolling restart of the app (maxUnavailable 0, so no downtime)
# The nodes only read secrets; writing a version needs an operator identity.
# Usage: PROJECT_ID=... PREFIX=... ops/rotate-db-password.sh
set -euo pipefail
[[ $# -eq 0 ]] || { echo "usage: PROJECT_ID=... PREFIX=... $0" >&2; exit 2; }
: "${PROJECT_ID:?set PROJECT_ID}" "${PREFIX:?set PREFIX}"
ns="$PREFIX"
id="${PREFIX}__${ns}__db-secrets__APP_RW_PASSWORD"

new=""
until [[ "$new" =~ [A-Z] && "$new" =~ [a-z] && "$new" =~ [0-9] ]]; do
  new=$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24 || true)
done
want=$(printf '%s' "$new" | sha256sum | cut -d' ' -f1)

printf '%s' "$new" | gcloud secrets versions add "$id" --project "$PROJECT_ID" --data-file=- >/dev/null
echo "1/4 new version in Secret Manager: $(gcloud secrets versions list "$id" --project "$PROJECT_ID" \
  --filter=state=enabled --sort-by=~createTime --limit 1 --format='value(name)')"

for _ in $(seq 1 40); do
  got=$(kubectl -n "$ns" get secret db-secrets -o jsonpath='{.data.APP_RW_PASSWORD}' | base64 -d | sha256sum | cut -d' ' -f1)
  [[ "$got" == "$want" ]] && break
  sleep 5
done
[[ "$got" == "$want" ]] || { echo "Kubernetes Secret was not synced in 200 s; nothing changed in the DB" >&2; exit 1; }
echo "2/4 Kubernetes Secret db-secrets synced (sha256 ${want:0:12}...)"

printf "ALTER ROLE app_rw PASSWORD '%s';\n" "$new" | \
  kubectl -n "$ns" exec -i statefulset/"$PREFIX"-postgres -- psql -v ON_ERROR_STOP=1 -U postgres -d campus -q
echo "3/4 ALTER ROLE app_rw done"

kubectl -n "$ns" rollout restart deployment/"$PREFIX"-app
kubectl -n "$ns" rollout status deployment/"$PREFIX"-app --timeout=180s
echo "4/4 app restarted with the new password"
