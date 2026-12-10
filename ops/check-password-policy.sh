#!/usr/bin/env bash
# CI gate: the password policy endpoint must reject weak passwords and accept
# strong ones (variant: min length 13, symbol not required).
# Usage: check-password-policy.sh <base-url>
set -euo pipefail
[[ $# -eq 1 ]] || { echo "usage: $0 <base-url>" >&2; exit 2; }
url="${1%/}/api/admin/check-password"
weak=("Short1Pass" "password123" "alllowercase1234" "ALLUPPERCASE1234" "NoDigitsHereAtAll" "Twelve1Chars")
strong=("TravelGrant2026" "Berlin1Conference" "LongEnough1Pass")
fail=0
check() { curl -sf -X POST "$url" -H 'content-type: application/json' -d "{\"password\":\"$1\"}" | jq -r .ok; }
for p in "${weak[@]}";   do r=$(check "$p"); echo "weak   ${#p} chars -> ok=$r";   [[ "$r" == "false" ]] || fail=1; done
for p in "${strong[@]}"; do r=$(check "$p"); echo "strong ${#p} chars -> ok=$r"; [[ "$r" == "true"  ]] || fail=1; done
[[ $fail -eq 0 ]] && echo "password policy OK" || { echo "password policy FAILED" >&2; exit 1; }
