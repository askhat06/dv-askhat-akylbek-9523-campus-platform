#!/bin/bash
# Sync step: GCP Secret Manager -> Kubernetes Secrets (runs every 2 min on the k3s server).
# Secret id: <PREFIX>__<namespace>__<k8s-secret>__<key>. Auth: the VM service account
# (metadata server), no key files. Values go to a private temp dir, never to argv or logs.
set -euo pipefail
: "${PREFIX:?}" "${PROJECT_ID:?}"
export KUBECONFIG=${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}
work=$(mktemp -d /tmp/secret-sync.XXXXXX)
chmod 700 "$work"
cleanup() { rm -rf -- "$work"; }
trap cleanup EXIT

for id in $(gcloud secrets list --project "$PROJECT_ID" --filter="name~/secrets/${PREFIX}__" --format='value(name.basename())'); do
  rest=${id#"${PREFIX}__"}
  ns=${rest%%__*}; rest=${rest#*__}; secret=${rest%%__*}; key=${rest#*__}
  mkdir -p "$work/$ns/$secret"
  if ! gcloud secrets versions access latest --secret "$id" --project "$PROJECT_ID" >"$work/$ns/$secret/$key" 2>/dev/null; then
    rm -f -- "$work/$ns/$secret/$key"   # no version yet (placeholder): skip
  fi
done

for dir in "$work"/*/*/; do
  [ -d "$dir" ] && [ -n "$(ls -A "$dir")" ] || continue
  secret=$(basename "$dir"); ns=$(basename "$(dirname "$dir")")
  kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
  kubectl -n "$ns" create secret generic "$secret" --from-file="$dir" --dry-run=client -o yaml \
    | kubectl label --local -f - app.kubernetes.io/managed-by=secret-manager-sync -o yaml \
    | kubectl apply -f -
done
echo "sync done $(date -u)"
