#!/bin/bash
set -e

echo "Fixing Grafana Prometheus data source..."

# Get Grafana password
GRAFANA_PASSWORD=$(kubectl get secret -n monitoring kube-prometheus-grafana -o jsonpath='{.data.admin-password}' | base64 -d)

# Update data source via API
kubectl run curl-temp --rm -i --restart=Never --image=curlimages/curl -n monitoring -- \
  curl -X PUT "http://admin:${GRAFANA_PASSWORD}@kube-prometheus-grafana.monitoring.svc.cluster.local/api/datasources/1" \
  -H "Content-Type: application/json" \
  -d '{
    "id": 1,
    "name": "Prometheus",
    "type": "prometheus",
    "url": "http://kube-prometheus-kube-prome-prometheus.monitoring.svc.cluster.local:9090",
    "access": "proxy",
    "isDefault": true
  }'

echo ""
echo "✓ Prometheus data source URL fixed"
echo "Refresh Grafana page and dashboards should work"
