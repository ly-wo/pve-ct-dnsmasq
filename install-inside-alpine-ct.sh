#!/bin/sh
set -eu

# Run this script inside an Alpine Proxmox LXC container.
#
# Example:
#   DOMAIN=dev.test TARGET_IP=192.168.1.100 ./install-inside-alpine-ct.sh

DOMAIN="${DOMAIN:-dev.test}"
TARGET_IP="${TARGET_IP:-192.168.1.100}"
LISTEN_ADDRESS="${LISTEN_ADDRESS:-0.0.0.0}"
UPSTREAM_DNS="${UPSTREAM_DNS:-}"
CONFIG_FILE="/etc/dnsmasq.d/10-wildcard-domain.conf"

if [ "$(id -u)" -ne 0 ]; then
  echo "Please run as root, for example: sudo $0"
  exit 1
fi

if ! command -v apk >/dev/null 2>&1; then
  echo "This installer expects an Alpine based CT with apk."
  exit 1
fi

if [ -z "${UPSTREAM_DNS}" ] && [ -f /etc/resolv.conf ]; then
  UPSTREAM_DNS="$(awk '/^nameserver[ \t]+/ && $2 !~ /^(127\.|::1$)/ { print $2 }' /etc/resolv.conf | xargs || true)"
fi

UPSTREAM_DNS="${UPSTREAM_DNS:-223.5.5.5 119.29.29.29 1.1.1.1}"

echo "Installing dnsmasq and DNS test tools..."
apk update
apk add --no-cache dnsmasq bind-tools

mkdir -p /etc/dnsmasq.d

echo "Writing ${CONFIG_FILE}..."
{
  echo "# Managed by pve-ct-dnsmasq/install-inside-alpine-ct.sh"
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
  echo "# Uncomment while debugging, then check: logread -f"
  echo "#log-queries"
} > "${CONFIG_FILE}"

if [ ! -f /etc/dnsmasq.conf ]; then
  touch /etc/dnsmasq.conf
fi

if ! grep -q '^conf-dir=/etc/dnsmasq.d' /etc/dnsmasq.conf; then
  echo "conf-dir=/etc/dnsmasq.d" >> /etc/dnsmasq.conf
fi

echo "Enabling and restarting dnsmasq..."
rc-update add dnsmasq default
service dnsmasq restart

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
