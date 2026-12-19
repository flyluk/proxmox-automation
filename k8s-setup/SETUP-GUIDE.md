# Complete Logging and Monitoring Setup Guide

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    Kubernetes Cluster                        │
│  ┌──────────────────────┐    ┌──────────────────────┐      │
│  │   Prometheus         │───▶│   Grafana            │      │
│  │   (Metrics Storage)  │    │   (Metrics UI)       │      │
│  │   Port: 9090         │    │   Port: 3000         │      │
│  └──────────────────────┘    │   IP: 192.168.1.52   │      │
│           ▲                   └──────────────────────┘      │
│           │                                                  │
│  ┌────────┴─────────────┐    ┌──────────────────────┐      │
│  │   Fluent Bit         │───▶│   OpenSearch         │      │
│  │   (Log Collector)    │    │   (Log Storage)      │      │
│  └──────────────────────┘    │   IP: 192.168.1.50   │      │
│                               └──────────┬───────────┘      │
│                                          │                  │
│                               ┌──────────▼───────────┐      │
│                               │ OpenSearch Dashboards│      │
│                               │ (Log UI)             │      │
│                               │ IP: 192.168.1.51     │      │
│                               └──────────────────────┘      │
└─────────────────────────────────────────────────────────────┘
                                   ▲
                                   │
┌──────────────────────────────────┴───────────────────────────┐
│                    External Host (dev-vm1)                    │
│  ┌──────────────────────┐    ┌──────────────────────┐       │
│  │   Node Exporter      │───▶│   Prometheus         │       │
│  │   (Host Metrics)     │    │   (scrapes)          │       │
│  │   Port: 9100         │    └──────────────────────┘       │
│  └──────────────────────┘                                    │
│  ┌──────────────────────┐    ┌──────────────────────┐       │
│  │   cAdvisor           │───▶│   Prometheus         │       │
│  │   (Docker Metrics)   │    │   (scrapes)          │       │
│  │   Port: 8080         │    └──────────────────────┘       │
│  └──────────────────────┘                                    │
│  ┌──────────────────────┐    ┌──────────────────────┐       │
│  │   Fluent Bit         │───▶│   OpenSearch         │       │
│  │   (Log Collector)    │    │   (sends logs)       │       │
│  └──────────────────────┘    └──────────────────────┘       │
└───────────────────────────────────────────────────────────────┘
```

## Part 1: Kubernetes Cluster Setup

### Step 1: Install Prometheus + Grafana (Metrics)
```bash
cd k8s-setup
./install-metrics-exporter.sh
```

**What it does:**
- Installs Prometheus for metrics collection
- Installs Grafana for visualization
- Configures Prometheus as Grafana data source

**Access:**
- Grafana: http://192.168.1.52
- Login: `admin` / Get password:
  ```bash
  kubectl get secret -n monitoring kube-prometheus-grafana -o jsonpath='{.data.admin-password}' | base64 -d
  ```

### Step 2: Install OpenSearch + Fluent Bit (Logs)
```bash
./install-opensearch-helm.sh
./install-fluent-bit.sh
```

**What it does:**
- Installs OpenSearch cluster (3 replicas)
- Installs OpenSearch Dashboards
- Installs Fluent Bit to collect K8s pod logs

**Access:**
- OpenSearch Dashboards: http://192.168.1.51:5601
- Login: `admin` / `Strong_password1`

### Step 3: Import Grafana Dashboards
```bash
# Get password
kubectl get secret -n monitoring kube-prometheus-grafana -o jsonpath='{.data.admin-password}' | base64 -d
```

In Grafana UI:
1. Go to **+ → Import dashboard**
2. Enter dashboard IDs:
   - **15760** - Kubernetes / Views / Global
   - **15761** - Kubernetes / Views / Namespaces
   - **15762** - Kubernetes / Views / Pods
3. Select **Prometheus** as data source

### Step 4: Create OpenSearch Index Pattern
In OpenSearch Dashboards:
1. Go to **Management → Index Patterns**
2. Create pattern: `fluent-bit*`
3. Time field: `@timestamp`
4. Go to **Discover** to view logs

## Part 2: External Host Setup (dev-vm1)

### Step 5: Install Node Exporter (Host Metrics)
```bash
./install-host-metrics-exporter.sh
```

**What it does:**
- Installs Node Exporter on host
- Exposes metrics at port 9100

### Step 6: Install cAdvisor (Docker Metrics)
```bash
./install-docker-exporter.sh
```

**What it does:**
- Runs cAdvisor as Docker container
- Exposes Docker metrics at port 8080

### Step 7: Add Host to Prometheus
```bash
./add-host-to-prometheus.sh 192.168.1.17 dev-vm1
./add-cadvisor-to-prometheus.sh 192.168.1.17 dev-vm1
```

**What it does:**
- Configures Prometheus to scrape host metrics
- Configures Prometheus to scrape Docker metrics

### Step 8: Install Fluent Bit (Host Logs)
```bash
./install-host-log-collector.sh
```

If errors occur:
```bash
./fix-host-fluent-bit.sh
```

**What it does:**
- Installs Fluent Bit on host
- Collects system logs (syslog, auth.log)
- Collects Docker container logs
- Sends to OpenSearch with fields:
  - `log_source: host`
  - `log_type: system` or `docker`
  - `container_name` (for Docker logs)
  - `hostname: dev-vm1`

## Part 3: Setup kubectl Completion
```bash
./setup-kubectl-completion.sh
source ~/.bashrc
```

Now you can use `kc` instead of `kubectl`.

## Access URLs

| Service | URL | Credentials |
|---------|-----|-------------|
| Grafana | http://192.168.1.52 | admin / (get from secret) |
| OpenSearch Dashboards | http://192.168.1.51:5601 | admin / Strong_password1 |
| Prometheus | kubectl port-forward -n monitoring svc/kube-prometheus-kube-prome-prometheus 9090:9090 | None |
| cAdvisor Web UI | http://192.168.1.17:8080 | None |

## Verification

### Check K8s Metrics
```bash
# In Grafana, run query:
up{job="node-exporter"}
```

### Check Host Metrics
```bash
# In Grafana, run query:
node_uname_info{job="node-exporter", instance="192.168.1.17:9100"}
```

### Check Docker Metrics
```bash
# In Grafana, run query:
container_memory_usage_bytes{name=~".+"}
```

### Check K8s Logs
In OpenSearch Dashboards:
```
kubernetes.namespace_name: "default"
```

### Check Host Logs
In OpenSearch Dashboards:
```
log_source: "host" AND log_type: "system"
```

### Check Docker Logs
In OpenSearch Dashboards:
```
log_source: "host" AND log_type: "docker"
container_name: "cadvisor"
```

## Useful Queries

### PromQL (Grafana)

**CPU Usage:**
```promql
100 - (avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
```

**Memory Usage:**
```promql
(1 - sum(node_memory_MemAvailable_bytes) by (instance) / sum(node_memory_MemTotal_bytes) by (instance)) * 100
```

**Docker Container CPU:**
```promql
rate(container_cpu_usage_seconds_total{name=~".+"}[5m]) * 100
```

**Docker Container Memory:**
```promql
container_memory_usage_bytes{name=~".+"} / 1024 / 1024
```

### Lucene (OpenSearch)

**Error logs:**
```
log: *error* OR log: *ERROR*
```

**Specific container:**
```
container_name: "cadvisor"
```

**System logs only:**
```
log_source: "host" AND log_type: "system"
```

## Troubleshooting

### Grafana shows N/A
```bash
# Check Prometheus data source URL
# Should be: http://kube-prometheus-kube-prome-prometheus.monitoring.svc.cluster.local:9090
```

### OpenSearch logs not appearing
```bash
# Check Fluent Bit
kubectl get pods -n kube-system -l app.kubernetes.io/name=fluent-bit
kubectl logs -n kube-system -l app.kubernetes.io/name=fluent-bit --tail=20
```

### Host Fluent Bit not working
```bash
sudo systemctl status fluent-bit
sudo journalctl -u fluent-bit -f
```

### cAdvisor not running
```bash
sudo docker ps | grep cadvisor
sudo docker logs cadvisor
```

## Scripts Summary

| Script | Purpose |
|--------|---------|
| `install-metrics-exporter.sh` | Install Prometheus + Grafana on K8s |
| `install-opensearch-helm.sh` | Install OpenSearch on K8s |
| `install-fluent-bit.sh` | Install Fluent Bit on K8s |
| `install-host-metrics-exporter.sh` | Install Node Exporter on host |
| `install-docker-exporter.sh` | Install cAdvisor on host |
| `install-host-log-collector.sh` | Install Fluent Bit on host |
| `add-host-to-prometheus.sh` | Add host to Prometheus scraping |
| `add-cadvisor-to-prometheus.sh` | Add cAdvisor to Prometheus |
| `fix-host-fluent-bit.sh` | Fix Fluent Bit config on host |
| `setup-kubectl-completion.sh` | Setup kubectl alias and completion |

## Cleanup

### Remove K8s monitoring
```bash
helm uninstall kube-prometheus -n monitoring
helm uninstall opensearch -n opensearch
helm uninstall fluent-bit -n kube-system
kubectl delete namespace monitoring opensearch
```

### Remove host monitoring
```bash
# Stop services
sudo systemctl stop node_exporter fluent-bit
sudo systemctl disable node_exporter fluent-bit

# Remove cAdvisor
sudo docker stop cadvisor
sudo docker rm cadvisor

# Remove files
sudo rm /usr/local/bin/node_exporter
sudo rm /etc/systemd/system/node_exporter.service
sudo rm -rf /etc/fluent-bit
```
