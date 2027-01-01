#!/bin/sh
# Creates the certificate of the portal when it is missing, when the address has changed, or when it
# ends in less than a month. Run at each start, before Traefik.
#
# Nobody has signed it: a browser shows a warning once on each device. See docs/files/installation.md.
set -eu

folder="${CERTIFICATE_FOLDER:-/certificate}"
certificate="$folder/portal.crt"
days=825 # The most that the phones of Apple accept.
month=2592000

if [ "$(cat "$folder/host" 2> /dev/null)" = "$PORTAL_HOST" ] &&
  openssl x509 -in "$certificate" -noout -checkend "$month" > /dev/null 2>&1; then
  echo "The certificate of $PORTAL_HOST is kept"
  exit 0
fi

case "$PORTAL_HOST" in
  *[!0-9.]*) name="DNS:$PORTAL_HOST" ;;
  *) name="IP:$PORTAL_HOST" ;;
esac
openssl req -x509 -nodes -days "$days" -newkey ec -pkeyopt ec_paramgen_curve:P-256 \
  -keyout "$folder/portal.key" -out "$certificate" \
  -subj "/CN=Coffre photos-videos" \
  -addext "subjectAltName=$name,DNS:localhost,IP:127.0.0.1" \
  -addext "extendedKeyUsage=serverAuth" 2> /dev/null

# For the user of Traefik, and nobody else.
chmod 400 "$folder/portal.key"
chown 1000:1000 "$folder/portal.key" "$certificate"
printf '%s' "$PORTAL_HOST" > "$folder/host"
echo "New certificate for $PORTAL_HOST, for $days days"
