#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=========================================="
echo "Patching Prometheus for k6 remote write"
echo "=========================================="

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>/dev/null || true
helm repo update

helm upgrade kube-prometheus prometheus-community/kube-prometheus-stack \
  -n monitoring \
  -f "${SCRIPT_DIR}/prometheus-values.yaml"

echo ""
echo "Waiting for Prometheus rollout..."
kubectl rollout status statefulset/kube-prometheus-kube-prome-prometheus -n monitoring --timeout=300s 2>/dev/null || \
  kubectl wait --for=condition=ready pod \
    -l app.kubernetes.io/name=prometheus \
    -n monitoring \
    --timeout=300s

PROM_URL="http://kube-prometheus-kube-prome-prometheus.monitoring.svc.cluster.local:9090/api/v1/write"

echo ""
echo "=========================================="
echo "Prometheus patched for k6"
echo "=========================================="
echo ""
echo "Remote write endpoint (in-cluster):"
echo "  ${PROM_URL}"
echo ""
echo "k6 env var:"
echo "  K6_PROMETHEUS_RW_SERVER_URL=${PROM_URL}"
