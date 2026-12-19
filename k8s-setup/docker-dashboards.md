# Docker Monitoring Dashboards for cAdvisor

## Working Dashboards

### Dashboard 14282 - cAdvisor Exporter (Recommended)
- **ID:** 14282
- **Works with:** cAdvisor metrics
- **Shows:** CPU, Memory, Network, Disk per container

**Import:**
1. Grafana → + → Import dashboard
2. Enter ID: `14282`
3. Select **Prometheus** data source
4. Click **Import**

### Dashboard 11600 - Docker Container & Host Metrics
- **ID:** 11600
- **Works with:** cAdvisor + Node Exporter
- **Shows:** Container and host metrics together

### Dashboard 193 - Docker Monitoring
- **ID:** 193
- **Works with:** cAdvisor
- **Shows:** Basic container metrics

## Manual Dashboard Creation

If pre-built dashboards don't work, create custom panels:

### Panel 1: Container CPU Usage
```promql
rate(container_cpu_usage_seconds_total{name=~".+"}[5m]) * 100
```

### Panel 2: Container Memory Usage (MB)
```promql
container_memory_usage_bytes{name=~".+"} / 1024 / 1024
```

### Panel 3: Container Network RX (MB/s)
```promql
rate(container_network_receive_bytes_total{name=~".+"}[5m]) / 1024 / 1024
```

### Panel 4: Container Network TX (MB/s)
```promql
rate(container_network_transmit_bytes_total{name=~".+"}[5m]) / 1024 / 1024
```

### Panel 5: Running Containers Count
```promql
count(container_last_seen{name=~".+"})
```

## Verify Metrics Available

In Grafana → Explore, test these queries:

```promql
# Check if cAdvisor is being scraped
up{job="cadvisor-dev-vm1"}

# List all containers
container_last_seen{name=~".+"}

# Container names
container_spec_memory_limit_bytes{name=~".+"}
```

## Troubleshooting

### No data in dashboard

1. **Check cAdvisor is running:**
   ```bash
   sudo docker ps | grep cadvisor
   curl http://192.168.1.17:8080/metrics | grep container_
   ```

2. **Check Prometheus is scraping:**
   - Go to Prometheus: http://192.168.1.50:9090/targets
   - Look for `cadvisor-dev-vm1` target
   - Should show "UP"

3. **Check metrics in Prometheus:**
   - Go to Prometheus: http://192.168.1.50:9090
   - Query: `container_memory_usage_bytes`
   - Should return data

### Dashboard shows "No data"

The dashboard might use different label names. Check your metrics:

```promql
# Your metrics use 'name' label
container_memory_usage_bytes{name="cadvisor"}

# Some dashboards expect 'container_label_com_docker_compose_service'
# You need to adjust the queries
```

## Create Simple Dashboard

1. **Create new dashboard** in Grafana
2. **Add panel** → Select visualization type
3. **Enter query** (examples above)
4. **Set panel title** and units
5. **Save dashboard**

## Recommended Setup

Create a dashboard with these panels:

| Panel | Query | Visualization |
|-------|-------|---------------|
| CPU Usage | `rate(container_cpu_usage_seconds_total{name=~".+"}[5m]) * 100` | Time series |
| Memory Usage | `container_memory_usage_bytes{name=~".+"} / 1024 / 1024` | Time series |
| Network I/O | `rate(container_network_receive_bytes_total{name=~".+"}[5m])` | Time series |
| Container Count | `count(container_last_seen{name=~".+"})` | Stat |
| Top CPU | `topk(5, rate(container_cpu_usage_seconds_total{name=~".+"}[5m]))` | Table |
| Top Memory | `topk(5, container_memory_usage_bytes{name=~".+"})` | Table |
