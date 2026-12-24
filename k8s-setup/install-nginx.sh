#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROXY_DIR="${SCRIPT_DIR}/reverse-proxy"
LAN_IP="192.168.1.176"
ROUTER_IP="192.168.1.172"

echo "=========================================="
echo "Installing nginx reverse proxy"
echo "=========================================="

if ! command -v kubectl >/dev/null 2>&1; then
  echo "ERROR: kubectl is not installed or not on PATH."
  exit 1
fi

if ! command -v openssl >/dev/null 2>&1; then
  echo "ERROR: openssl is not installed or not on PATH."
  exit 1
fi

if ! kubectl get namespace metallb-system >/dev/null 2>&1; then
  echo "ERROR: MetalLB namespace 'metallb-system' not found."
  echo "Enable MetalLB before installing the nginx reverse proxy."
  exit 1
fi

ensure_tls_secret() {
  local secret_name="$1"
  local common_name="$2"

  if kubectl get secret "${secret_name}" -n edge >/dev/null 2>&1; then
    echo "  Secret edge/${secret_name} already exists"
    return
  fi

  echo "  Creating self-signed Secret edge/${secret_name}"
  local workdir
  workdir="$(mktemp -d /tmp/edge-tls.XXXXXX)"
  openssl req -x509 -nodes -newkey rsa:2048 -days 825 \
    -keyout "${workdir}/tls.key" \
    -out "${workdir}/tls.crt" \
    -subj "/CN=${common_name}" \
    -addext "subjectAltName=DNS:simpleqa.test.local,DNS:simpleqa.dev-vm1.test.local,DNS:simpleqa.flyluk.com,IP:${LAN_IP},IP:${ROUTER_IP}" \
    >/dev/null 2>&1
  kubectl create secret tls "${secret_name}" \
    -n edge \
    --cert="${workdir}/tls.crt" \
    --key="${workdir}/tls.key"
  rm -rf "${workdir}"
}

echo ""
echo "Step 1/5: Creating namespace and MetalLB pool..."
kubectl apply -f "${PROXY_DIR}/namespace.yaml"
kubectl apply -f "${PROXY_DIR}/metallb.yaml"

echo ""
echo "Step 2/5: Applying nginx and ACME config..."
kubectl apply -f "${PROXY_DIR}/configmap.yaml"
kubectl apply -f "${PROXY_DIR}/acme-configmap.yaml"

echo ""
echo "Step 3/5: Ensuring TLS secrets..."
ensure_tls_secret edge-tls "simpleqa.test.local"
ensure_tls_secret edge-tls-public "simpleqa.flyluk.com"

echo ""
echo "Step 4/5: Deploying nginx..."
kubectl apply -f "${PROXY_DIR}/deployment.yaml"
kubectl apply -f "${PROXY_DIR}/service.yaml"
kubectl apply -f "${PROXY_DIR}/service-router.yaml"

echo ""
echo "Step 5/5: Restarting nginx so ConfigMap changes take effect..."
kubectl -n edge rollout restart deployment/nginx-reverse-proxy
kubectl rollout status deployment/nginx-reverse-proxy -n edge --timeout=180s

echo ""
echo "=========================================="
echo "nginx reverse proxy installed"
echo "=========================================="
echo ""
kubectl -n edge get pods,svc
echo ""
echo "LAN proxy:    http://${LAN_IP}  https://${LAN_IP}"
echo "Router proxy: http://${ROUTER_IP}  https://${ROUTER_IP}"
echo ""
echo "Check:"
echo "  curl -kI https://${LAN_IP}/healthz"
echo "  curl -I --resolve simpleqa.flyluk.com:443:${LAN_IP} https://simpleqa.flyluk.com/"
echo ""
echo "Issue or replace the public Let's Encrypt certificate:"
echo "  ${PROXY_DIR}/issue-cert.sh"
echo "Use --staging first for a Let's Encrypt test certificate."
