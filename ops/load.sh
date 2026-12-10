#!/usr/bin/env bash
# Generate load for the HPA / rolling-update demos and count failed requests.
# Usage: load.sh <base-url> <seconds> [concurrency]
set -euo pipefail
[[ $# -ge 2 ]] || { echo "usage: $0 <base-url> <seconds> [concurrency]" >&2; exit 2; }
url="${1%/}"; secs="$2"; conc="${3:-20}"
end=$((SECONDS + secs)); ok=0; fail=0
out=$(mktemp); trap 'rm -f "$out"' EXIT
worker() { while ((SECONDS < end)); do curl -s -o /dev/null -w '%{http_code}\n' --max-time 5 "$url/api/items?limit=100" || echo 000; done; }
for _ in $(seq "$conc"); do worker >>"$out" & done
wait
ok=$(grep -c '^200$' "$out" || true); fail=$(grep -vc '^200$' "$out" || true)
echo "requests ok=$ok failed=$fail"
[[ "$fail" -eq 0 ]]
