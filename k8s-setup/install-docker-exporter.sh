#!/bin/bash
set -e

echo "Installing cAdvisor for Docker metrics..."

# Run cAdvisor as Docker container
sudo docker run -d \
  --name=cadvisor \
  --restart=always \
  --volume=/:/rootfs:ro \
  --volume=/var/run:/var/run:ro \
  --volume=/sys:/sys:ro \
  --volume=/var/lib/docker/:/var/lib/docker:ro \
  --volume=/dev/disk/:/dev/disk:ro \
  --publish=8080:8080 \
  --privileged \
  --device=/dev/kmsg \
  gcr.io/cadvisor/cadvisor:latest

echo "✓ cAdvisor installed"
echo ""
echo "Metrics available at: http://$(hostname -I | awk '{print $1}'):8080/metrics"
echo "Web UI: http://$(hostname -I | awk '{print $1}'):8080"
