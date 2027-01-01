#!/usr/bin/env bash
# Checks which service answers to each address, through the real Traefik. Run by the CI, with stubs.yml.
#   bash app/tests/routes.sh [address of the portal]
set -euo pipefail

portal="${1:-https://127.0.0.1}"
failures=0

ask() { curl --silent --insecure --path-as-is --max-time 10 "$@"; }

check() { # what, actual, expected
  if [ "$2" = "$3" ]; then
    echo "ok    $1"
  else
    echo "FAIL  $1: $2, expected $3"
    failures=$((failures + 1))
  fi
}

goes_to() { # path, service
  check "$1 goes to $2" "$(ask "$portal$1" | tr -d '\r' | sed -n 's/^Name: //p')" "$2"
}

is_refused() { # path
  check "$1 is refused" "$(ask --output /dev/null --write-out '%{http_code}' "$portal$1")" 403
}

goes_to / iam-frontend
goes_to /admin/journal iam-frontend
goes_to /coffret iam-frontend
goes_to /api/iam/health iam-backend
goes_to /api/coffre/vaults coffre-backend
goes_to /coffre coffre-frontend
goes_to /coffre/ coffre-frontend
goes_to /coffre/42/albums/%C3%89t%C3%A9 coffre-frontend
# Names that a photo can have: "50%.jpg", "a#1.jpg", "a;b.jpg".
goes_to /api/coffre/vaults/42/files/50%25.jpg coffre-backend
goes_to /api/coffre/vaults/42/files/a%231%3Bb.jpg coffre-backend

# The API between the services, by every way to write it.
is_refused /internal/v1/authorize
is_refused /INTERNAL/v1/audit
is_refused /api/iam/../../internal/v1/authorize
is_refused /api/coffre/%2e%2e/%2e%2e/internal/v1/authorize
is_refused /api
is_refused /api/other

# The address of the visitor, in the audit log and the limits, is the one that Traefik sees.
invented="$(ask --header 'X-Forwarded-For: 6.6.6.6' "$portal/api/iam/me" | grep -ci '6\.6\.6\.6' || true)"
check "an invented address is ignored" "$invented" 0

redirect="$(curl --silent --output /dev/null --write-out '%{http_code} %{redirect_url}' "${portal/https/http}/compte")"
check "http goes to https" "$redirect" "301 $portal/compte"

[ "$failures" = 0 ] || exit 1
