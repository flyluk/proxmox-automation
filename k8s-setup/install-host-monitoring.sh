#!/bin/bash
set -e

HOST_IP="${1:-$(hostname -I | awk '{print $1}')}"
HOST_NAME="${2:-$(hostname)}"
OPENSEARCH_IP="${3:-192.168.1.50}"

echo "=========================================="
echo "Installing Host Monitoring"
echo "Host: $HOST_NAME ($HOST_IP)"
echo "=========================================="

# Install Node Exporter
echo ""
echo "Step 1/5: Installing Node Exporter..."
./install-host-metrics-exporter.sh

# Install cAdvisor
echo ""
echo "Step 2/5: Installing cAdvisor..."
sudo bash install-docker-exporter.sh

# Install Fluent Bit
echo ""
echo "Step 3/5: Installing Fluent Bit..."
curl https://raw.githubusercontent.com/fluent/fluent-bit/master/install.sh | sh

# Configure Fluent Bit
echo ""
echo "Step 4/5: Configuring Fluent Bit..."

sudo tee /etc/fluent-bit/docker-name.lua > /dev/null <<'EOF'
function add_container_name(tag, timestamp, record)
    local filepath = record["filepath"]
    if filepath then
        local container_id = filepath:match("/var/lib/docker/containers/([^/]+)/")
        if container_id then
            local handle = io.popen("docker inspect -f '{{.Name}}' " .. container_id .. " 2>/dev/null")
            local container_name = handle:read("*a")
            handle:close()
            if container_name and container_name ~= "" then
                record["container_name"] = container_name:gsub("^/", ""):gsub("\n", "")
                record["container_id"] = container_id:sub(1, 12)
            end
        end
    end
    return 2, timestamp, record
end
EOF

sudo tee /etc/fluent-bit/parsers.conf > /dev/null <<'EOF'
[PARSER]
    Name   docker
    Format json
    Time_Key time
    Time_Format %Y-%m-%dT%H:%M:%S.%L
    Time_Keep On
EOF

sudo tee /etc/fluent-bit/fluent-bit.conf > /dev/null <<EOF
[SERVICE]
    Flush        5
    Daemon       Off
    Log_Level    info
    Parsers_File parsers.conf

[INPUT]
    Name              tail
    Path              /var/log/syslog
    Tag               host.syslog
    Refresh_Interval  5

[INPUT]
    Name              tail
    Path              /var/log/auth.log
    Tag               host.auth
    Refresh_Interval  5

[INPUT]
    Name              tail
    Path              /var/lib/docker/containers/*/*-json.log
    Parser            docker
    Tag               docker.*
    Refresh_Interval  5
    Path_Key          filepath

[INPUT]
    Name              systemd
    Tag               host.systemd
    Systemd_Filter    _SYSTEMD_UNIT=docker.service

[FILTER]
    Name    modify
    Match   host.*
    Add     hostname \${HOSTNAME}
    Add     log_source host
    Add     log_type system

[FILTER]
    Name    modify
    Match   docker.*
    Add     hostname \${HOSTNAME}
    Add     log_source host
    Add     log_type docker

[FILTER]
    Name    lua
    Match   docker.*
    script  /etc/fluent-bit/docker-name.lua
    call    add_container_name

[OUTPUT]
    Name              opensearch
    Match             *
    Host              $OPENSEARCH_IP
    Port              9200
    HTTP_User         admin
    HTTP_Passwd       Strong_password1
    Index             host-logs
    Suppress_Type_Name On
    tls               On
    tls.verify        Off
EOF

sudo systemctl enable fluent-bit
sudo systemctl restart fluent-bit

# Wait and check if Fluent Bit started successfully
sleep 3
if ! sudo systemctl is-active --quiet fluent-bit; then
    echo "Fluent Bit failed to start, checking logs..."
    sudo journalctl -u fluent-bit -n 20 --no-pager
    echo "Retrying Fluent Bit start..."
    sudo systemctl restart fluent-bit
    sleep 3
fi

# Add to Prometheus
echo ""
echo "Step 5/5: Adding to Prometheus..."
./add-host-to-prometheus.sh $HOST_IP $HOST_NAME
./add-cadvisor-to-prometheus.sh $HOST_IP $HOST_NAME

# Wait for Prometheus to reload
echo "Waiting for Prometheus to reload configuration..."
sleep 10

echo ""
echo "=========================================="
echo "✓ Host Monitoring Installed!"
echo "=========================================="
echo ""
echo "Services running:"
echo "  Node Exporter: http://$HOST_IP:9100/metrics"
echo "  cAdvisor: http://$HOST_IP:8080"
echo "  Fluent Bit: sudo systemctl status fluent-bit"
echo ""
echo "Verify in Prometheus:"
echo "  node_uname_info{job=\"node-exporter\", instance=\"$HOST_IP:9100\"}"
echo "  container_memory_usage_bytes{name=~\".+\"}"
