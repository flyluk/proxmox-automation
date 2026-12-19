#!/bin/bash
set -euo pipefail

echo "=========================================="
echo "Installing k6 Operator"
echo "=========================================="

helm repo add grafana https://grafana.github.io/helm-charts 2>/dev/null || true
helm repo update

helm upgrade --install k6-operator grafana/k6-operator \
  -n k6-system \
  --create-namespace \
  --wait \
  --timeout 5m

echo ""
echo "Waiting for k6 operator..."
kubectl wait --for=condition=available deployment/k6-operator-controller-manager \
  -n k6-system \
  --timeout=300s 2>/dev/null || \
  kubectl wait --for=condition=ready pod \
    -l control-plane=controller-manager \
    -n k6-system \
    --timeout=300s

echo ""
echo "=========================================="
echo "k6 Operator installed in namespace k6-system"
echo "=========================================="
