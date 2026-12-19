#!/bin/bash
set -e

HOST_IP="${1:-192.168.1.17}"
HOST_NAME="${2:-dev-vm1}"

echo "Adding host ${HOST_NAME} (${HOST_IP}) to Prometheus..."

# Create ServiceMonitor for external host
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: external-node-${HOST_NAME}
  namespace: monitoring
  labels:
    app: node-exporter
    job: node-exporter
spec:
  type: ClusterIP
  clusterIP: None
  ports:
  - name: metrics
    port: 9100
    targetPort: 9100
---
apiVersion: v1
kind: Endpoints
metadata:
  name: external-node-${HOST_NAME}
  namespace: monitoring
  labels:
    app: node-exporter
subsets:
- addresses:
  - ip: ${HOST_IP}
  ports:
  - name: metrics
    port: 9100
    protocol: TCP
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: external-node-${HOST_NAME}
  namespace: monitoring
  labels:
    release: kube-prometheus
spec:
  selector:
    matchLabels:
      app: node-exporter
  endpoints:
  - port: metrics
    interval: 30s
    relabelings:
    - sourceLabels: [__address__]
      targetLabel: job
      replacement: node-exporter
EOF

echo "✓ Host ${HOST_NAME} added to Prometheus"
echo ""
echo "Verify in Prometheus:"
echo "  kubectl port-forward -n monitoring svc/kube-prometheus-kube-prome-prometheus 9090:9090"
echo "  Open: http://localhost:9090/targets"
echo "  Look for: external-node-${HOST_NAME}"
