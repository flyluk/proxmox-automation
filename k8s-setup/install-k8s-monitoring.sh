#!/bin/bash
set -e

echo "=========================================="
echo "Installing K8s Monitoring Stack"
echo "=========================================="

# Install Prometheus + Grafana
echo ""
echo "Step 1/3: Installing Prometheus + Grafana..."
./install-metrics-exporter.sh

# Install OpenSearch
echo ""
echo "Step 2/3: Installing OpenSearch..."
./install-opensearch-helm.sh

# Install Fluent Bit
echo ""
echo "Step 3/3: Installing Fluent Bit..."
./install-fluent-bit.sh

# Wait for pods to be ready
echo ""
echo "Waiting for pods to be ready..."
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=grafana -n monitoring --timeout=120s 2>/dev/null || true
kubectl wait --for=condition=ready pod -l app.kubernetes.io/instance=opensearch -n opensearch --timeout=120s 2>/dev/null || true

# Expose services via LoadBalancer
echo ""
echo "Exposing services..."
kubectl patch svc opensearch-cluster-master -n opensearch -p '{"spec":{"type":"LoadBalancer"}}'
kubectl patch svc opensearch-dashboards -n opensearch -p '{"spec":{"type":"LoadBalancer"}}'
kubectl patch svc kube-prometheus-grafana -n monitoring -p '{"spec":{"type":"LoadBalancer"}}'

echo ""
echo "=========================================="
echo "✓ K8s Monitoring Stack Installed!"
echo "=========================================="
echo ""
echo "Waiting for services to get external IPs..."
sleep 30

GRAFANA_IP=$(kubectl get svc -n monitoring kube-prometheus-grafana -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
OPENSEARCH_DASH_IP=$(kubectl get svc -n opensearch opensearch-dashboards -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
GRAFANA_PASSWORD=$(kubectl get secret -n monitoring kube-prometheus-grafana -o jsonpath='{.data.admin-password}' | base64 -d)

echo ""
echo "Access URLs:"
echo "  Grafana: http://${GRAFANA_IP}"
echo "  OpenSearch Dashboards: http://${OPENSEARCH_DASH_IP}:5601"
echo ""
echo "Credentials:"
echo "  Grafana: admin / ${GRAFANA_PASSWORD}"
echo "  OpenSearch: admin / Strong_password1"
echo ""
echo "Verify Prometheus data source:"
echo "  1. Open Grafana"
echo "  2. Go to Configuration → Data Sources → Prometheus"
echo "  3. Click 'Save & Test' - should show 'Successfully queried'"
echo ""
echo "Import dashboards:"
echo "  Dashboard IDs: 15760, 15761, 15762"
