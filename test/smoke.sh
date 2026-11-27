#!/bin/sh
# Smoke test with a throwaway plain age key (no Secure Enclave, no Touch ID) in a temp dir.
#   test/smoke.sh [path/to/secret]   default: bin/secret next to this file
set -eu
SECRET=${1:-$(cd "$(dirname "$0")/.." && pwd)/bin/secret}
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
tmp=$(mktemp -d)
export SECRETS_FILE="$tmp/.env.encrypted" SOPS_AGE_KEY_FILE="$tmp/keys.txt" SECRET_RUN_DIR="$tmp/run"
trap '"$SECRET" lock; rm -rf "$tmp"' EXIT

age-keygen -o "$SOPS_AGE_KEY_FILE" 2>/dev/null
pub=$(age-keygen -y "$SOPS_AGE_KEY_FILE")
printf 'alpha=one\nbeta=two\n' > "$tmp/plain.env"
sops encrypt --age "$pub" --input-type dotenv --output-type dotenv "$tmp/plain.env" > "$SECRETS_FILE"
rm "$tmp/plain.env"

fail() { echo "FAIL: $*" >&2; exit 1; }
check() { [ "$2" = "$3" ] || fail "$1: expected [$3], got [$2]"; }

check list "$("$SECRET" list | tr '\n' ' ')" "alpha beta "
check status-locked "$("$SECRET" status)" "locked"
check get "$("$SECRET" get alpha)" "one"
case $("$SECRET" status) in unlocked,*) ;; *) fail "agent did not start" ;; esac
check get-cached "$("$SECRET" get beta)" "two"
"$SECRET" get missing 2>/dev/null && fail "missing key returned 0"
printf 'three' | "$SECRET" set gamma
check status-after-set "$("$SECRET" status)" "locked"
check get-new "$("$SECRET" get gamma)" "three"
check get-nocache "$(SECRET_NO_CACHE=1 "$SECRET" get alpha)" "one"
check all "$("$SECRET" all | sort | tr '\n' ' ')" "alpha=one beta=two gamma=three "
"$SECRET" lock
check status-after-lock "$("$SECRET" status)" "locked"
echo "ok"
