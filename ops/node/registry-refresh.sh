#!/bin/bash
# Refresh the Artifact Registry pull secret from the VM service account token
# (access tokens live 1 hour; the timer runs every 30 minutes). No key files.
set -euo pipefail
: "${PREFIX:?}" "${REGISTRY:?}"
export KUBECONFIG=${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}
token=$(curl -sf -H 'Metadata-Flavor: Google' \
  http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token | jq -r .access_token)
kubectl -n "$PREFIX" create secret docker-registry registry-pull \
  --docker-server="${REGISTRY%%/*}" --docker-username=oauth2accesstoken --docker-password="$token" \
  --dry-run=client -o yaml | kubectl apply -f -
