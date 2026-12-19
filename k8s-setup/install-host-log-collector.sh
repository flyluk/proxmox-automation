#!/bin/bash
set -e

echo "Installing Fluent Bit on host machine for system and Docker logs..."

# Install Fluent Bit
curl https://raw.githubusercontent.com/fluent/fluent-bit/master/install.sh | sh

# Configure Fluent Bit
sudo tee /etc/fluent-bit/fluent-bit.conf > /dev/null <<'EOF'
[SERVICE]
    Flush        5
    Daemon       Off
    Log_Level    info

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
    Path              /var/lib/docker/containers/*/*.log
    Parser            docker
    Tag               docker.*
    Refresh_Interval  5

[INPUT]
    Name              systemd
    Tag               host.systemd
    Systemd_Filter    _SYSTEMD_UNIT=docker.service

[FILTER]
    Name    modify
    Match   *
    Add     hostname ${HOSTNAME}

[OUTPUT]
    Name              opensearch
    Match             *
    Host              192.168.1.50
    Port              9200
    HTTP_User         admin
    HTTP_Passwd       Strong_password1
    Index             host-logs
    Suppress_Type_Name On
    tls               On
    tls.verify        Off

[PARSER]
    Name   docker
    Format json
    Time_Key time
    Time_Format %Y-%m-%dT%H:%M:%S.%L
    Time_Keep On
EOF

# Start Fluent Bit
sudo systemctl enable fluent-bit
sudo systemctl restart fluent-bit

echo "✓ Fluent Bit installed and configured"
echo ""
echo "Logs will be sent to OpenSearch at 192.168.1.50:9200"
echo "Index: host-logs"
echo ""
echo "Check status: sudo systemctl status fluent-bit"
echo "View logs: sudo journalctl -u fluent-bit -f"
