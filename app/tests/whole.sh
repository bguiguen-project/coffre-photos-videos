#!/usr/bin/env bash
# Uses the real images together, from the first password to the audit log. Run by the CI, which has no
# Windows service: a vault cannot be opened here, and the gallery must say why.
#   bash app/tests/whole.sh <address of the portal> <temporary password of admin>
set -euo pipefail

portal="$1"
temporary="$2"
password="a password only for this test"
cookies="$(mktemp)"
trap 'rm -f "$cookies"' EXIT

fail() { echo "FAIL  $*"; exit 1; }

# Prints the body, and fails on another status than the expected one.
call() { # status, method, path, [JSON]
  local expected="$1" method="$2" path="$3" body="${4:-}" answer status options=()
  [ "$method" = GET ] || options=(--header "Origin: $portal" --header "Content-Type: application/json" --data "${body:-{\}}")
  answer="$(curl --silent --insecure --max-time 20 --cookie "$cookies" --cookie-jar "$cookies" \
    --request "$method" "${options[@]}" --write-out '\n%{http_code}' "$portal$path")"
  status="${answer##*$'\n'}"
  answer="${answer%$'\n'*}"
  [ "$status" = "$expected" ] || fail "$method $path: $status, expected $expected. $answer"
  echo "ok    $method $path: $status" >&2
  printf '%s' "$answer"
}

sign_in() { call 200 POST /api/iam/auth/login "{\"username\":\"admin\",\"password\":\"$1\"}" > /dev/null; }

call 401 GET /api/iam/me > /dev/null
call 401 GET /api/coffre/vaults > /dev/null
sign_in "$temporary"
# The temporary password only opens the page to change it.
call 401 GET /api/coffre/vaults > /dev/null
call 200 POST /api/iam/me/password "{\"currentPassword\":\"$temporary\",\"newPassword\":\"$password\"}" > /dev/null
sign_in "$password"

me="$(call 200 GET /api/iam/me | jq --raw-output .id)"
vault="$(call 201 POST /api/iam/admin/vaults "{\"name\":\"Test\",\"volumeFile\":\"test.hc\",\"ownerId\":\"$me\"}" | jq --raw-output '.id')"

# The API of the vault has verified the session and asked the portal for the right, then did not find
# the Windows service.
call 503 GET /api/coffre/vaults | jq --exit-status '.code == "HOST_UNREACHABLE"' > /dev/null || fail "the reason is not said"
call 503 GET "/api/coffre/vaults/$vault" > /dev/null
call 404 GET /api/coffre/vaults/00000000-0000-4000-8000-000000000000 > /dev/null

# The refusal is written by one API, in the log of the other.
sleep 2
call 200 GET "/api/iam/admin/audit?limit=50" | jq --exit-status 'any(.data[]; .type == "access.denied")' > /dev/null || fail "no refusal in the audit log"

for page in / /coffre/; do
  call 200 GET "$page" | grep '<div id="root">' > /dev/null || fail "$page is not the application"
done
echo "Everything works together"
