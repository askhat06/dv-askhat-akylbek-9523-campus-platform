#!/usr/bin/env bash
# Check that the app answers: liveness, readiness (DB + storage) and the API.
#
# Usage: healthcheck.sh <base-url> [retries]     e.g. healthcheck.sh http://54.1.2.3 5
# Exit:  0 healthy, 1 unhealthy, 2 usage error
set -euo pipefail

usage() { echo "usage: $0 <base-url> [retries]" >&2; exit 2; }
[[ $# -ge 1 && $# -le 2 ]] || usage
[[ "$1" =~ ^https?:// ]] || usage
url="${1%/}"; retries="${2:-3}"

check() { # name path expected-code
  local code
  for ((i = 1; i <= retries; i++)); do
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$url$2" || echo 000)
    if [[ "$code" == "$3" ]]; then echo "OK   $1 ($2 -> $code)"; return 0; fi
    sleep 2
  done
  echo "FAIL $1 ($2 -> $code, expected $3)" >&2
  return 1
}

failed=0
check liveness  /healthz   200 || failed=1
check readiness /readyz    200 || failed=1
check api       /api/items 200 || failed=1
check metrics   /metrics   200 || failed=1
if [[ $failed -ne 0 ]]; then
  echo "UNHEALTHY: try  kubectl -n dv-askhat-akylbek-9523 get pods; kubectl logs deploy/dv-askhat-akylbek-9523-app" >&2
  exit 1
fi
echo "HEALTHY: $url"
