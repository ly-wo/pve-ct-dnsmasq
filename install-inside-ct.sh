#!/usr/bin/env bash
set -euo pipefail

# Run this script inside a Debian/Ubuntu Proxmox LXC container.
#
# Example:
#   DOMAIN=dev.test TARGET_IP=192.168.1.100 ./install-inside-ct.sh

DOMAIN="${DOMAIN:-dev.test}"
TARGET_IP="${TARGET_IP:-192.168.1.100}"
LISTEN_ADDRESS="${LISTEN_ADDRESS:-0.0.0.0}"
UPSTREAM_DNS="${UPSTREAM_DNS:-}"
CONFIG_FILE="/etc/dnsmasq.d/10-wildcard-domain.conf"

if [[ "$(id -u)" -ne 0 ]]; then
  echo "Please run as root, for example: sudo $0"
  exit 1
fi

if ! command -v apt-get >/dev/null 2>&1; then
  echo "This installer expects a Debian/Ubuntu based CT with apt-get."
  exit 1
fi

if [[ -z "${UPSTREAM_DNS}" && -f /etc/resolv.conf ]]; then
  UPSTREAM_DNS="$(awk '/^nameserver[ \t]+/ && $2 !~ /^(127\.|::1$)/ { print $2 }' /etc/resolv.conf | xargs || true)"
fi

UPSTREAM_DNS="${UPSTREAM_DNS:-223.5.5.5 119.29.29.29 1.1.1.1}"

echo "Installing dnsmasq and DNS test tools..."
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y dnsmasq dnsutils

echo "Writing ${CONFIG_FILE}..."
{
  echo "# Managed by pve-ct-dnsmasq/install-inside-ct.sh"
  echo "# Wildcard DNS: ${DOMAIN} and all subdomains -> ${TARGET_IP}"
  echo "# Non-matching domains are forwarded to the upstream DNS servers below."
  echo
  echo "port=53"
  echo "domain-needed"
  echo "bogus-priv"
  echo "no-resolv"
  echo "no-hosts"
  echo
  for dns in ${UPSTREAM_DNS}; do
    echo "server=${dns}"
  done
  echo
  echo "listen-address=${LISTEN_ADDRESS}"
  echo "bind-interfaces"
  echo
  echo "address=/${DOMAIN}/${TARGET_IP}"
  echo
  echo "cache-size=10000"
  echo "local-ttl=60"
  echo
  echo "# Uncomment while debugging, then check: journalctl -u dnsmasq -f"
  echo "#log-queries"
} > "${CONFIG_FILE}"

echo "Checking whether something already listens on port 53..."
if ss -lntup 2>/dev/null | grep -E '(:53[[:space:]]|:53$)' >/dev/null; then
  ss -lntup | grep -E '(:53[[:space:]]|:53$)' || true
  echo
  echo "If dnsmasq fails to start, another service may already be using port 53."
  echo "On Ubuntu CTs this is often systemd-resolved. See README.md for the fix."
fi

echo "Enabling and restarting dnsmasq..."
systemctl enable dnsmasq
systemctl restart dnsmasq

echo
echo "Testing local DNS resolution..."
dig "@127.0.0.1" "${DOMAIN}" +short
dig "@127.0.0.1" "api.${DOMAIN}" +short

echo
echo "Done."
echo "Wildcard domain : *.${DOMAIN}"
echo "Target IP       : ${TARGET_IP}"
echo "Listen address  : ${LISTEN_ADDRESS}"
echo "Upstream DNS    : ${UPSTREAM_DNS}"
echo "Fallback mode   : non-matching domains are forwarded upstream"
echo
echo "Now set your router DHCP DNS, or each client DNS, to this CT's IP address."
