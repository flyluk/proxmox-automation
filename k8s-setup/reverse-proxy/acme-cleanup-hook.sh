#!/usr/bin/env bash
set -euo pipefail

k() {
  if [[ "$(id -u)" -eq 0 ]]; then
    sudo -u flyluk -H kubectl "$@"
  else
    kubectl "$@"
  fi
}

k -n edge create configmap edge-acme \
  --from-literal=placeholder=acme \
  --dry-run=client -o yaml | k apply -f -
