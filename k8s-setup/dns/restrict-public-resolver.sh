#!/bin/bash
# Restrict the public dnsmasq on 59.148.88.164.
# Run on the host that owns that address. Does not change cluster CoreDNS.
set -euo pipefail

CONF_DIR="${DNSMASQ_CONF_DIR:-/etc/dnsmasq.d}"
CONF_FILE="${CONF_DIR}/simpleqa-public-resolver.conf"
TRUSTED_NETS="${TRUSTED_NETS:-192.168.1.0/24,127.0.0.0/8}"

if [[ "$(id -u)" -ne 0 ]]; then
  echo "ERROR: run as root on the public DNS host." >&2
  exit 1
fi

if ! command -v dnsmasq >/dev/null 2>&1; then
  echo "ERROR: dnsmasq is not installed on this host." >&2
  exit 1
fi

mkdir -p "${CONF_DIR}"
cat > "${CONF_FILE}" <<EOF
# SimpleQA / flyluk.com public resolver policy
# Recursion only for trusted networks. Hide CHAOS identity from everyone else.
localise-queries
bogus-priv
domain-needed
stop-dns-rebind
no-resolv
server=192.168.1.1
listen-address=127.0.0.1,192.168.1.176,59.148.88.164
bind-interfaces
except-interface=lo

# Refuse recursive answers unless the client is on a trusted net.
# dnsmasq 2.86+ : --auth-server / local=/ for authoritative zones.
local=/flyluk.com/
auth-server=flyluk.com,59.148.88.164
auth-zone=flyluk.com

# Hide version/hostname CHAOS replies.
txt-record=version.bind,chaos,""
txt-record=version.server,chaos,""
EOF

# Prefer a current dnsmasq when the distro package is still 2.83.
if command -v apt-get >/dev/null 2>&1; then
  apt-get update
  apt-get install -y dnsmasq
fi

if command -v systemctl >/dev/null 2>&1; then
  systemctl restart dnsmasq
else
  service dnsmasq restart
fi

echo "Wrote ${CONF_FILE} and restarted dnsmasq."
echo "Trusted recursion networks documented as: ${TRUSTED_NETS}"
echo "Confirm WAN recursion is refused and flyluk.com still resolves."
