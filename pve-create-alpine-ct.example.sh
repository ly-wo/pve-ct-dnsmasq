#!/usr/bin/env bash
set -euo pipefail

# Optional helper for the Proxmox VE host.
# Edit the variables below before running this on the PVE host.

CTID="${CTID:-121}"
HOSTNAME="${HOSTNAME:-dnsmasq-alpine}"
STORAGE="${STORAGE:-local-lvm}"
TEMPLATE="${TEMPLATE:-local:vztmpl/alpine-default.tar.xz}"
ROOTFS_SIZE="${ROOTFS_SIZE:-1}"
MEMORY="${MEMORY:-128}"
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

if [ "${TEMPLATE}" = "local:vztmpl/alpine-default.tar.xz" ]; then
  cat <<'EOF'
Please set TEMPLATE to an Alpine template that exists on your PVE host.

Find one:
  pveam update
  pveam available --section system | grep alpine

Download one:
  pveam download local <template-name>

Then run, for example:
  TEMPLATE=local:vztmpl/<template-name> ./pve-create-alpine-ct.example.sh
EOF
  exit 1
fi

cat <<EOF
About to create Alpine CT ${CTID}.

Hostname : ${HOSTNAME}
Template : ${TEMPLATE}
Storage  : ${STORAGE}
IP       : ${IP_CIDR}
Gateway  : ${GATEWAY}

Use 'pveam available --section system | grep alpine' to find the exact
template name on your PVE host, then download it with:
  pveam download local <template-name>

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
echo "Alpine CT ${CTID} created and started."
echo "Next:"
echo "  pct push ${CTID} install-inside-alpine-ct.sh /root/install-inside-alpine-ct.sh --perms 755"
echo "  pct exec ${CTID} -- env DOMAIN=dev.test TARGET_IP=192.168.1.100 /root/install-inside-alpine-ct.sh"
