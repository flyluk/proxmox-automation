#!/bin/bash
set -e

echo "Installing Prometheus and metrics exporters..."

# Create namespace if not exists
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

cat > prometheus-values.yaml <<EOF
prometheus:
  prometheusSpec:
    remoteWrite: []
    enableRemoteWriteReceiver: true
    enableFeatures:
      - native-histograms

grafana:
  service:
    type: LoadBalancer
  sidecar:
    dashboards:
      enabled: true
      SCProvider: true
      env:
        SKIP_TLS_VERIFY: "true"
    datasources:
      enabled: true
      env:
        SKIP_TLS_VERIFY: "true"
EOF

# Install kube-prometheus-stack
helm upgrade --install kube-prometheus prometheus-community/kube-prometheus-stack \
  -n monitoring \
  --create-namespace \
  -f prometheus-values.yaml

echo "✓ Prometheus installed - Metrics stored locally"
echo ""
echo "Access Grafana:"
GRAFANA_IP=$(kubectl get svc -n monitoring kube-prometheus-grafana -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true)
if [ -n "${GRAFANA_IP}" ]; then
  echo "  http://${GRAFANA_IP}"
else
  echo "  kubectl get svc -n monitoring kube-prometheus-grafana  # wait for EXTERNAL-IP"
fi
echo "  Login: admin / $(kubectl get secret -n monitoring kube-prometheus-grafana -o jsonpath='{.data.admin-password}' 2>/dev/null | base64 -d || echo 'prom-operator')"
