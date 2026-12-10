#!/usr/bin/env bash
# Deploy an image tag to the k3s cluster. Runs ON the k3s server: from CI through
# an IAP-tunnelled OS Login SSH session, or by hand. The repo is public, so the
# manifests are fetched at the exact git ref that was built.
#
# Usage: sudo deploy.sh <image-tag> [git-ref]   e.g. deploy.sh 3f2c1ab 3f2c1ab | deploy.sh v1.2.0 v1.2.0
set -euo pipefail

usage() { echo "usage: $0 <image-tag> [git-ref]" >&2; exit 2; }
[[ $# -ge 1 && $# -le 2 ]] || usage
tag="$1"; ref="${2:-$1}"
[[ "$tag" != "latest" ]] || { echo "error: never deploy 'latest'" >&2; exit 2; }

# shellcheck disable=SC1091
source /etc/default/platform   # PREFIX PROJECT_ID REGION REGISTRY KUBECONFIG
export KUBECONFIG PREFIX PROJECT_ID REGISTRY
repo_url="${REPO_URL:-https://github.com/askhat06/${PREFIX}-campus-platform.git}"
src="${SRC_DIR:-/opt/platform}"

if [[ -n "${SRC_DIR:-}" ]]; then
  sha="local"   # manual run from an uploaded copy (bootstrap/testing only)
else
  command -v git >/dev/null || { apt-get update -qq && apt-get install -y -qq git; }
  if [[ ! -d "$src/.git" ]]; then
    [[ -e "$src" ]] && mv "$src" "$src.bootstrap.$(date +%s)"   # copy uploaded by hand before CI existed
    git clone -q "$repo_url" "$src"
  fi
  git -C "$src" remote set-url origin "$repo_url"
  git -C "$src" fetch -q --tags origin "$ref"
  git -C "$src" checkout -q --force FETCH_HEAD
  sha=$(git -C "$src" rev-parse --short HEAD)
fi

work=$(mktemp -d /tmp/deploy.XXXXXX)
trap 'rm -rf -- "$work"' EXIT
cp -R "$src/k8s" "$work/"
sed -i "s|REGISTRY|${REGISTRY}|; s|IMAGE_TAG|${tag}|" "$work/k8s/app/kustomization.yaml"
sed -i "s|IMAGE_TAG|${tag}|; s|GIT_SHA_VALUE|${sha}|" "$work/k8s/app/deployment.yaml"

/usr/local/sbin/registry-refresh.sh >/dev/null
/usr/local/sbin/sync-secrets.sh >/dev/null

# 1) platform add-ons through the k3s helm-controller
kubectl apply -f "$work/k8s/platform/"
# 2) databases (+ ops scripts for the backup CronJob)
kubectl -n "$PREFIX" create configmap "${PREFIX}-ops-scripts" \
  --from-file="$src/ops/backup.sh" --from-file="$src/ops/restore.sh" --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -k "$work/k8s/db"
kubectl -n "$PREFIX" rollout status statefulset/"${PREFIX}-postgres" --timeout=300s
# 3) the app
kubectl apply -k "$work/k8s/app"
# 4) monitoring objects need the Prometheus Operator CRDs
if kubectl get crd servicemonitors.monitoring.coreos.com >/dev/null 2>&1; then
  kubectl apply -k "$work/k8s/monitoring"
fi
kubectl -n "$PREFIX" rollout status deployment/"${PREFIX}-app" --timeout=300s
kubectl -n "$PREFIX" get deploy,pods -o wide
echo "deployed image tag=${tag} git=${sha}"
