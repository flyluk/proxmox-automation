#!/usr/bin/env bash
set -euo pipefail

TOKEN="${CERTBOT_TOKEN:?}"
VALIDATION="${CERTBOT_VALIDATION:?}"
NS=edge
CM=edge-acme

k() {
  if [[ "$(id -u)" -eq 0 ]]; then
    sudo -u flyluk -H kubectl "$@"
  else
    kubectl "$@"
  fi
}

k -n "$NS" create configmap "$CM" \
  --from-literal="$TOKEN=$VALIDATION" \
  --dry-run=client -o yaml | k apply -f -

# ConfigMap volumes can take about a minute to appear in every nginx pod.
for i in $(seq 1 90); do
  ready=1
  pods="$(k -n "$NS" get pods -l app=nginx-reverse-proxy -o jsonpath='{.items[*].metadata.name}')"
  if [[ -z "$pods" ]]; then
    ready=0
  fi
  for pod in $pods; do
    body="$(k -n "$NS" exec "$pod" -- wget -qO- --header='Host: simpleqa.flyluk.com' \
      "http://127.0.0.1/.well-known/acme-challenge/${TOKEN}" 2>/dev/null || true)"
    if [[ "$body" != "$VALIDATION" ]]; then
      ready=0
      break
    fi
  done
  if [[ "$ready" -eq 1 ]]; then
    served="$(curl -fsS --max-time 10 --resolve simpleqa.flyluk.com:80:192.168.1.176 \
      "http://simpleqa.flyluk.com/.well-known/acme-challenge/${TOKEN}" || true)"
    if [[ "$served" == "$VALIDATION" ]]; then
      exit 0
    fi
  fi
  sleep 2
done

echo "ACME challenge token ${TOKEN} was not served in time" >&2
exit 1
