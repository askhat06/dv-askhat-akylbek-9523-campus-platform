#!/usr/bin/env bash
# Called by CI: run ops/deploy.sh on the k3s server through an IAP tunnel with
# OS Login (CI service account via Workload Identity Federation, no SSH keys stored).
# Usage: ci-deploy.sh <image-tag> <git-ref>
set -euo pipefail
[[ $# -eq 2 ]] || { echo "usage: $0 <image-tag> <git-ref>" >&2; exit 2; }
ZONE=us-central1-a
VM=dv-askhat-akylbek-9523-k3s-server
gcloud compute ssh "$VM" --zone "$ZONE" --tunnel-through-iap --quiet \
  --command "sudo bash -s -- '$1' '$2'" <ops/deploy.sh
