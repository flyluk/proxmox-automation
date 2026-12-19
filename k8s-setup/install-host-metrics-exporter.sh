#!/bin/bash
set -e

echo "Installing Node Exporter for host metrics..."

# Download Node Exporter
VERSION="1.8.2"
wget https://github.com/prometheus/node_exporter/releases/download/v${VERSION}/node_exporter-${VERSION}.linux-amd64.tar.gz
tar xvfz node_exporter-${VERSION}.linux-amd64.tar.gz
sudo mv node_exporter-${VERSION}.linux-amd64/node_exporter /usr/local/bin/
rm -rf node_exporter-${VERSION}.linux-amd64*

# Create systemd service
sudo tee /etc/systemd/system/node_exporter.service > /dev/null <<'EOF'
[Unit]
Description=Node Exporter
After=network.target

[Service]
Type=simple
User=nobody
ExecStart=/usr/local/bin/node_exporter

[Install]
WantedBy=multi-user.target
EOF

# Start Node Exporter
sudo systemctl daemon-reload
sudo systemctl enable node_exporter
sudo systemctl start node_exporter

echo "✓ Node Exporter installed"
echo ""
echo "Metrics available at: http://$(hostname -I | awk '{print $1}'):9100/metrics"
echo ""
echo "Add to Prometheus scrape config:"
echo "  - job_name: 'host-machine'"
echo "    static_configs:"
echo "      - targets: ['$(hostname -I | awk '{print $1}'):9100']"
