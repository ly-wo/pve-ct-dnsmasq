# PVE CT dnsmasq

This template runs `dnsmasq` directly inside a Proxmox VE LXC/CT, without Docker.

There are two variants:

- Debian/Ubuntu CT: easiest and most familiar
- Alpine CT: smaller and closer to a minimal appliance

Default rule:

```txt
dev.test and *.dev.test -> 192.168.1.100
```

## 1. Create or Choose a CT

Recommended CT:

- Debian 12, Ubuntu 22.04/24.04, or Alpine
- Static LAN IP, for example `192.168.1.10/24`
- Memory: 128-256 MB is enough
- Unprivileged CT is fine
- Start on boot: enabled

If you want an example Debian/Ubuntu PVE host script, edit and run:

```bash
./pve-create-ct.example.sh
```

For a smaller Alpine CT, edit and run:

```bash
./pve-create-alpine-ct.example.sh
```

The `TEMPLATE` name must match a template that exists on your PVE host. The Alpine example intentionally asks you to set the template name because PVE template filenames vary by version.

Find Alpine templates on the PVE host:

```bash
pveam update
pveam available --section system | grep alpine
```

Download one:

```bash
pveam download local <template-name>
```

## 2. Install dnsmasq Inside the CT

Copy `install-inside-ct.sh` into the CT, then run:

```bash
chmod +x install-inside-ct.sh
sudo DOMAIN=dev.test TARGET_IP=192.168.1.100 ./install-inside-ct.sh
```

For Alpine, copy `install-inside-alpine-ct.sh` into the CT, then run:

```bash
chmod +x install-inside-alpine-ct.sh
DOMAIN=dev.test TARGET_IP=192.168.1.100 ./install-inside-alpine-ct.sh
```

Meaning:

- `DOMAIN=dev.test`: the domain suffix handled by dnsmasq
- `TARGET_IP=192.168.1.100`: the IP returned for `dev.test` and all subdomains
- `UPSTREAM_DNS`: optional upstream DNS for non-matching domains. If omitted, the installer tries to reuse the CT's current `/etc/resolv.conf` nameservers.

Examples that will resolve to `192.168.1.100`:

```txt
dev.test
api.dev.test
app.dev.test
a.b.dev.test
```

Non-matching domains are not rewritten. They are forwarded to upstream DNS:

```txt
github.com
google.com
example.com
```

If you want to keep using your router or ISP DNS as the original upstream, run the installer like this:

```bash
sudo DOMAIN=dev.test TARGET_IP=192.168.1.100 UPSTREAM_DNS=192.168.1.1 ./install-inside-ct.sh
```

For Alpine:

```bash
DOMAIN=dev.test TARGET_IP=192.168.1.100 UPSTREAM_DNS=192.168.1.1 ./install-inside-alpine-ct.sh
```

## 3. Test

Inside the CT:

```bash
dig @127.0.0.1 api.dev.test +short
```

From another LAN machine:

```bash
dig @192.168.1.10 api.dev.test +short
```

Expected output:

```txt
192.168.1.100
```

Test a non-matching domain:

```bash
dig @192.168.1.10 github.com +short
```

It should return the normal public DNS result from your upstream DNS, not `192.168.1.100`.

## 4. Use It on Your LAN

Set your router DHCP DNS server to the CT IP, for example:

```txt
192.168.1.10
```

Or manually set a single client device's DNS to the CT IP.

If PVE firewall or CT firewall is enabled, allow inbound:

```txt
UDP 53
TCP 53
```

## 5. HTTPS Note

DNS only points the domain to an IP. HTTPS also needs a certificate that matches the domain.

For local development, you can use `mkcert` to create a trusted wildcard cert:

```bash
mkcert -install
mkcert "dev.test" "*.dev.test"
```

Then configure the certificate in Nginx, Caddy, Traefik, or your app.

## 6. Port 53 Conflict

If `dnsmasq` cannot start, check:

```bash
sudo ss -lntup | grep ':53'
```

On Ubuntu CTs, `systemd-resolved` may occupy port 53. You can disable its DNS stub:

```bash
sudo mkdir -p /etc/systemd/resolved.conf.d
cat <<'EOF' | sudo tee /etc/systemd/resolved.conf.d/no-stub.conf
[Resolve]
DNSStubListener=no
EOF

sudo systemctl restart systemd-resolved
sudo systemctl restart dnsmasq
```

## 7. Change the Rule Later

Edit:

```bash
sudo nano /etc/dnsmasq.d/10-wildcard-domain.conf
```

Then restart:

```bash
sudo systemctl restart dnsmasq
```
