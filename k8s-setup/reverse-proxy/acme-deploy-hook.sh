#!/usr/bin/env bash
set -euo pipefail

LIVE_DIR="/etc/letsencrypt/live/simpleqa.flyluk.com"
WORKDIR=""

k() {
  if [[ "$(id -u)" -eq 0 ]]; then
    sudo -u flyluk -H kubectl "$@"
  else
    kubectl "$@"
  fi
}

cleanup() {
  if [[ -n "$WORKDIR" && -d "$WORKDIR" ]]; then
    rm -rf "$WORKDIR"
  fi
}
trap cleanup EXIT

# /etc/letsencrypt/live is root-only, so copy PEMs where flyluk kubectl can read them.
WORKDIR="$(mktemp -d /tmp/edge-tls-public.XXXXXX)"
chmod 755 "$WORKDIR"
if [[ "$(id -u)" -eq 0 ]]; then
  cp -L "${LIVE_DIR}/fullchain.pem" "${WORKDIR}/tls.crt"
  cp -L "${LIVE_DIR}/privkey.pem" "${WORKDIR}/tls.key"
  chown flyluk:flyluk "$WORKDIR" "${WORKDIR}/tls.crt" "${WORKDIR}/tls.key"
else
  sudo cp -L "${LIVE_DIR}/fullchain.pem" "${WORKDIR}/tls.crt"
  sudo cp -L "${LIVE_DIR}/privkey.pem" "${WORKDIR}/tls.key"
  sudo chown flyluk:flyluk "$WORKDIR" "${WORKDIR}/tls.crt" "${WORKDIR}/tls.key"
fi
chmod 644 "${WORKDIR}/tls.crt"
chmod 600 "${WORKDIR}/tls.key"

k -n edge create secret tls edge-tls-public \
  --cert="${WORKDIR}/tls.crt" \
  --key="${WORKDIR}/tls.key" \
  --dry-run=client -o yaml | k apply -f -

want="$(openssl x509 -in "${WORKDIR}/tls.crt" -noout -fingerprint -sha256)"
for i in $(seq 1 60); do
  ready=1
  for pod in $(k -n edge get pods -l app=nginx-reverse-proxy -o jsonpath='{.items[*].metadata.name}'); do
    got="$(k -n edge exec "$pod" -- cat /etc/nginx/tls-public/tls.crt | openssl x509 -noout -fingerprint -sha256 || true)"
    if [[ "$got" != "$want" ]]; then
      ready=0
      break
    fi
  done
  if [[ "$ready" -eq 1 ]]; then
    break
  fi
  if [[ "$i" -eq 60 ]]; then
    echo "edge-tls-public was not mounted into every nginx pod in time" >&2
    exit 1
  fi
  sleep 2
done

for pod in $(k -n edge get pods -l app=nginx-reverse-proxy -o jsonpath='{.items[*].metadata.name}'); do
  k -n edge exec "$pod" -- nginx -s reload
done
