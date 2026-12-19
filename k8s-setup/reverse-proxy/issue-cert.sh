#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
DOMAIN="simpleqa.flyluk.com"
STAGING_FLAG=()
FORCE_FLAG=()
SERVER_FLAG=(--server https://acme-v02.api.letsencrypt.org/directory)

if [[ "${1:-}" == "--staging" ]]; then
  STAGING_FLAG=(--staging)
  SERVER_FLAG=()
fi

if sudo test -f "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem"; then
  issuer="$(sudo openssl x509 -in "/etc/letsencrypt/live/${DOMAIN}/fullchain.pem" -noout -issuer || true)"
  if [[ "${1:-}" != "--staging" && "$issuer" == *"STAGING"* ]]; then
    FORCE_FLAG=(--force-renewal)
  fi
fi

sudo certbot certonly \
  --manual \
  --preferred-challenges http \
  --manual-auth-hook "${ROOT}/acme-auth-hook.sh" \
  --manual-cleanup-hook "${ROOT}/acme-cleanup-hook.sh" \
  --deploy-hook "${ROOT}/acme-deploy-hook.sh" \
  --agree-tos \
  --register-unsafely-without-email \
  --non-interactive \
  --keep-until-expiring \
  "${STAGING_FLAG[@]}" \
  "${FORCE_FLAG[@]}" \
  "${SERVER_FLAG[@]}" \
  -d "$DOMAIN"

sudo "${ROOT}/acme-deploy-hook.sh"
