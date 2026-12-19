#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DNS_DIR="${SCRIPT_DIR}/dns"
DNS_IP="192.168.1.176"

echo "=========================================="
echo "Installing LAN DNS"
echo "=========================================="

if ! command -v kubectl >/dev/null 2>&1; then
  echo "ERROR: kubectl is not installed or not on PATH."
  exit 1
fi

if ! kubectl get namespace metallb-system >/dev/null 2>&1; then
  echo "ERROR: MetalLB namespace 'metallb-system' not found."
  echo "Enable MetalLB before installing LAN DNS."
  exit 1
fi

echo ""
echo "Step 1/4: Creating namespace and MetalLB pool..."
kubectl apply -f "${DNS_DIR}/namespace.yaml"
kubectl apply -f "${DNS_DIR}/metallb.yaml"

echo ""
echo "Step 2/4: Applying CoreDNS config..."
kubectl apply -f "${DNS_DIR}/configmap.yaml"

echo ""
echo "Step 3/4: Deploying CoreDNS..."
kubectl apply -f "${DNS_DIR}/deployment.yaml"
kubectl apply -f "${DNS_DIR}/service.yaml"

echo ""
echo "Step 4/4: Waiting for DNS to become ready..."
kubectl rollout status deployment/lan-dns -n dns --timeout=180s

for i in $(seq 1 30); do
  ASSIGNED_IP="$(kubectl get svc lan-dns -n dns -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true)"
  if [ "${ASSIGNED_IP}" = "${DNS_IP}" ]; then
    break
  fi
  if [ "${i}" -eq 30 ]; then
    echo "WARNING: lan-dns LoadBalancer IP is '${ASSIGNED_IP:-pending}', expected ${DNS_IP}."
  fi
  sleep 2
done

echo ""
echo "=========================================="
echo "LAN DNS installed"
echo "=========================================="
echo ""
kubectl -n dns get pods,svc
echo ""
echo "DNS server: ${DNS_IP}"
echo ""
echo "Check:"
echo "  dig @${DNS_IP} microk8s-vm1.test.local A +short"
echo "  dig @${DNS_IP} google.com A +short"
echo ""
echo "The previous DNS host must stay offline."
echo "Two machines answering on ${DNS_IP} will conflict."
