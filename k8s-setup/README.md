# Kubernetes Lab Setup

Observability, host monitoring, LAN DNS, reverse proxy, and shop-demo load testing for the MicroK8s cluster.

## Quick Start

### 1. Install the cluster monitoring stack
```bash
./install-k8s-monitoring.sh
```

This installs Prometheus + Grafana, OpenSearch, and Fluent Bit, then exposes Grafana and OpenSearch Dashboards with LoadBalancer IPs.

Grafana:
```bash
kubectl get svc -n monitoring kube-prometheus-grafana
# http://<EXTERNAL-IP>  or  http://grafana.test.local
```
Login: `admin` / Get password with:
```bash
kubectl get secret -n monitoring kube-prometheus-grafana -o jsonpath='{.data.admin-password}' | base64 -d
```

OpenSearch Dashboards:
```bash
kubectl get svc -n opensearch opensearch-dashboards
# http://<EXTERNAL-IP>:5601  or  http://opensearch-dashboards.test.local:5601
```
Login: `admin` / `Strong_password1`

You can also install the pieces separately:
```bash
./install-metrics-exporter.sh
./install-opensearch-helm.sh
./install-fluent-bit.sh
```

Prometheus stores metrics locally. The remote-write receiver and native histograms are enabled so k6 can send results into Prometheus.

### 2. Monitor an external host (optional)
```bash
./install-host-monitoring.sh 192.168.1.17 dev-vm1
```

This installs Node Exporter, cAdvisor, and host Fluent Bit, then adds the host to Prometheus scraping.

### 3. LAN DNS and reverse proxy (optional)
```bash
./install-dns.sh
./install-nginx.sh
```

CoreDNS answers on `192.168.1.176:53`. nginx shares that address on ports 80 and 443, and is also published on `192.168.1.172`. Re-running `./install-nginx.sh` restarts nginx so ConfigMap changes take effect.

The SimpleQA proxy limits login and POST rates, hides `/issue-api/metrics` and `/test-api/metrics`, and rejects bodies larger than 50 MiB. See [`dns/README.md`](dns/README.md), [`dns/public-resolver-policy.md`](dns/public-resolver-policy.md), and [`reverse-proxy/README.md`](reverse-proxy/README.md).

## Architecture

```
K8s Cluster
├── Prometheus → Grafana (CPU/RAM/Network metrics)
├── Fluent Bit → OpenSearch (Application logs)
├── CoreDNS (LAN DNS on 192.168.1.176)
└── nginx reverse proxy (HTTP/HTTPS)

External host (for example dev-vm1)
├── Node Exporter → Prometheus
├── cAdvisor → Prometheus
└── Fluent Bit → OpenSearch
```

## Grafana Dashboards

Import pre-built dashboards:
1. Go to **+ → Import dashboard**
2. Enter dashboard ID:
   - **15760** - Kubernetes / Views / Global (recommended)
   - **15761** - Kubernetes / Views / Namespaces
   - **15762** - Kubernetes / Views / Pods
   - **6417** - Kubernetes Cluster (Prometheus)
   - **13770** - Kubernetes Cluster Monitoring
   - **14282** - cAdvisor Exporter (Docker containers)
   - **19665** - k6 Prometheus
   - **18030** - k6 Prometheus (native histograms)
3. Select **Prometheus** as data source
4. Click **Import**

See: `../docs/recommended-dashboards.md` and [`docker-dashboards.md`](docker-dashboards.md)

## OpenSearch Dashboards

Create index pattern for logs:
1. Go to **Management → Index Patterns**
2. Create pattern: `fluent-bit*`
3. Time field: `@timestamp`
4. Go to **Discover** to view logs

Host logs use `log_source: host`. Docker logs also include `container_name`.

See: `../docs/create-log-visualizations.md` for dashboard creation

## Shop Demo + k6 Load Testing

Deploy a sample login + shopping cart app and run Grafana k6 performance tests against it. The app source lives in the sibling `shop-demo` directory (`../../shop-demo` from this folder).

### Deploy the app

```bash
# Requires nfs-storage StorageClass
./install-shop-demo.sh
```

Creates namespace `shop-demo` with PostgreSQL, FastAPI API, and React web UI.

Demo login: `demo@shop.local` / `demo1234`

### Enable k6 → Prometheus → Grafana

```bash
./patch-prometheus-for-k6.sh   # one-time: enable remote write receiver
./install-k6-operator.sh       # one-time: install k6 Operator
```

### Run load tests

```bash
./run-k6-shop-test.sh smoke    # 1 VU, 30s sanity check
./run-k6-shop-test.sh load     # ramp to 50 VUs, login + cart flow
```

Import k6 Grafana dashboards: **19665** (standard), **18030** (native histograms).

See `../../shop-demo/README.md` for full details.

### Teardown

```bash
./uninstall-shop-demo.sh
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

**Disk Usage:**
```promql
(1 - sum(node_filesystem_avail_bytes{mountpoint="/"}) by (instance) / sum(node_filesystem_size_bytes{mountpoint="/"}) by (instance)) * 100
```

**Pod CPU Requests:**
```promql
sum(kube_pod_container_resource_requests{resource="cpu"}) / sum(kube_node_status_allocatable{resource="cpu"}) * 100
```

**Pod Memory Requests:**
```promql
sum(kube_pod_container_resource_requests{resource="memory"}) / sum(kube_node_status_allocatable{resource="memory"}) * 100
```

### Lucene (OpenSearch)

**Error logs:**
```
log: *error* OR log: *ERROR* OR log: *failed*
```

**Pod restarts:**
```
log: *restart* OR log: *Restarting*
```

**Crash loops:**
```
log: *CrashLoopBackOff* OR log: *Back-off*
```

**Host Docker logs:**
```
log_source: "host" AND log_type: "docker"
```

## Troubleshooting

### Grafana shows N/A
- Check Prometheus is running: `kubectl get pods -n monitoring | grep prometheus`
- Verify data source: Grafana → Configuration → Data Sources → Prometheus
- Repair the data source URL: `./fix-grafana-prometheus-datasource.sh`
- Use compatible dashboards (15760, 6417, 13770)

### OpenSearch logs not appearing
- Check Fluent Bit: `kubectl get pods -n kube-system -l app.kubernetes.io/name=fluent-bit`
- Check logs: `kubectl logs -n kube-system -l app.kubernetes.io/name=fluent-bit --tail=20`
- Verify index exists: OpenSearch → Management → Index Patterns

### Host Fluent Bit not working
```bash
sudo systemctl status fluent-bit
./fix-host-fluent-bit.sh
```

### SSL Errors in Logs
- Harmless - services are working
- To reduce: `./reduce-opensearch-ssl-errors.sh`

## Scripts

| Script | Purpose |
|--------|---------|
| `install-k8s-monitoring.sh` | Install Prometheus, Grafana, OpenSearch, and Fluent Bit |
| `install-metrics-exporter.sh` | Install Prometheus + Grafana |
| `install-opensearch-helm.sh` | Install OpenSearch |
| `install-fluent-bit.sh` | Install log collector |
| `setup-grafana-datasource.sh` | Configure Prometheus data source |
| `import-k8s-dashboards.sh` | Import Grafana dashboards |
| `fix-grafana-dashboards.sh` | Get Grafana password |
| `fix-grafana-prometheus-datasource.sh` | Repair Grafana Prometheus data source URL |
| `disable-prometheus-remote-write.sh` | Stop Prometheus → OpenSearch |
| `install-host-monitoring.sh` | Install host metrics, Docker metrics, and host logs |
| `install-host-metrics-exporter.sh` | Install Node Exporter on the host |
| `install-docker-exporter.sh` | Run cAdvisor for Docker metrics |
| `install-host-log-collector.sh` | Install Fluent Bit on the host |
| `add-host-to-prometheus.sh` | Scrape host Node Exporter from Prometheus |
| `add-cadvisor-to-prometheus.sh` | Scrape host cAdvisor from Prometheus |
| `fix-host-fluent-bit.sh` | Repair host Fluent Bit config |
| `install-dns.sh` | Install LAN CoreDNS on 192.168.1.176 |
| `dns/restrict-public-resolver.sh` | Restrict the public dnsmasq resolver on 59.148.88.164 |
| `install-nginx.sh` | Install nginx reverse proxy on 192.168.1.176 and 192.168.1.172 |
| `install-shop-demo.sh` | Deploy shop demo app (FastAPI + React + PostgreSQL) |
| `uninstall-shop-demo.sh` | Remove shop demo namespace |
| `patch-prometheus-for-k6.sh` | Enable Prometheus remote write for k6 |
| `install-k6-operator.sh` | Install Grafana k6 Operator |
| `run-k6-shop-test.sh` | Run smoke or load k6 test against shop demo |

## Documentation

- [`SETUP-GUIDE.md`](SETUP-GUIDE.md) - Cluster and host monitoring walkthrough
- [`dns/README.md`](dns/README.md) - LAN CoreDNS
- [`dns/public-resolver-policy.md`](dns/public-resolver-policy.md) - Public DNS policy for flyluk.com
- [`reverse-proxy/README.md`](reverse-proxy/README.md) - nginx reverse proxy, request limits, and certificates
- [`docker-dashboards.md`](docker-dashboards.md) - Docker/cAdvisor Grafana dashboards
- `../docs/opensearch-vs-grafana-comparison.md` - Which tool to use
- `../docs/k8s-metrics-dashboard-guide.md` - Grafana setup guide
- `../docs/k8s-health-dashboard-guide.md` - Health monitoring
- `../docs/recommended-dashboards.md` - Best Grafana dashboards
- `fix-dashboard-queries.md` - Fix query errors

## Access URLs

```bash
# Grafana (metrics)
kubectl get svc -n monitoring kube-prometheus-grafana
# http://grafana.test.local

# OpenSearch Dashboards (logs)
kubectl get svc -n opensearch opensearch-dashboards
# http://opensearch-dashboards.test.local:5601

# Prometheus (raw metrics)
kubectl port-forward -n monitoring svc/kube-prometheus-kube-prome-prometheus 9090:9090
# http://localhost:9090

# LAN DNS
dig @192.168.1.176 grafana.test.local A +short
```

## Cleanup

```bash
# Remove monitoring
helm uninstall kube-prometheus -n monitoring
kubectl delete namespace monitoring

# Remove logging
helm uninstall opensearch -n opensearch
helm uninstall fluent-bit -n kube-system
kubectl delete namespace opensearch

# Remove shop demo
./uninstall-shop-demo.sh
```
