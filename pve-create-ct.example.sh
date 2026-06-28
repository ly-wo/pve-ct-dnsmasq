#!/usr/bin/env bash
set -euo pipefail

# Optional helper for the Proxmox VE host.
# Edit the variables below before running this on the PVE host.

CTID="${CTID:-120}"
HOSTNAME="${HOSTNAME:-dnsmasq}"
STORAGE="${STORAGE:-local-lvm}"
TEMPLATE="${TEMPLATE:-local:vztmpl/debian-12-standard_12.7-1_amd64.tar.zst}"
ROOTFS_SIZE="${ROOTFS_SIZE:-4}"
MEMORY="${MEMORY:-256}"
CORES="${CORES:-1}"
BRIDGE="${BRIDGE:-vmbr0}"
IP_CIDR="${IP_CIDR:-192.168.1.10/24}"
GATEWAY="${GATEWAY:-192.168.1.1}"
DNS_SERVER="${DNS_SERVER:-223.5.5.5}"
PASSWORD="${PASSWORD:-changeme}"

if ! command -v pct >/dev/null 2>&1; then
  echo "This script must run on a Proxmox VE host with pct available."
  exit 1
fi

cat <<EOF
About to create CT ${CTID}.

Hostname : ${HOSTNAME}
Template : ${TEMPLATE}
Storage  : ${STORAGE}
IP       : ${IP_CIDR}
Gateway  : ${GATEWAY}

Press Ctrl+C now if these values are wrong.
EOF
sleep 5

pct create "${CTID}" "${TEMPLATE}" \
  --hostname "${HOSTNAME}" \
  --storage "${STORAGE}" \
  --rootfs "${STORAGE}:${ROOTFS_SIZE}" \
  --memory "${MEMORY}" \
  --cores "${CORES}" \
  --net0 "name=eth0,bridge=${BRIDGE},ip=${IP_CIDR},gw=${GATEWAY}" \
  --nameserver "${DNS_SERVER}" \
  --password "${PASSWORD}" \
  --unprivileged 1 \
  --features nesting=0 \
  --onboot 1 \
  --start 1

echo
echo "CT ${CTID} created and started."
echo "Next:"
echo "  pct enter ${CTID}"
echo "  apt-get update && apt-get install -y curl"
echo "  Copy install-inside-ct.sh into the CT and run it."
