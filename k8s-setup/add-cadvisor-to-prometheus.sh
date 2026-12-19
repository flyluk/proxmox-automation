#!/bin/bash
set -e

HOST_IP="${1:-192.168.1.17}"
HOST_NAME="${2:-dev-vm1}"

echo "Adding cAdvisor to Prometheus..."

cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: cadvisor-${HOST_NAME}
  namespace: monitoring
  labels:
    app: cadvisor
spec:
  type: ClusterIP
  clusterIP: None
  ports:
  - name: metrics
    port: 8080
    targetPort: 8080
---
apiVersion: v1
kind: Endpoints
metadata:
  name: cadvisor-${HOST_NAME}
  namespace: monitoring
  labels:
    app: cadvisor
subsets:
- addresses:
  - ip: ${HOST_IP}
  ports:
  - name: metrics
    port: 8080
    protocol: TCP
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: cadvisor-${HOST_NAME}
  namespace: monitoring
  labels:
    release: kube-prometheus
spec:
  selector:
    matchLabels:
      app: cadvisor
  endpoints:
  - port: metrics
    interval: 30s
    path: /metrics
EOF

echo "✓ cAdvisor added to Prometheus"
echo "Docker container metrics available with job=cadvisor-${HOST_NAME}"
