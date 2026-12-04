#!/bin/bash
# iPhone side (run over ssh root@172.16.42.1): default route + DNS
# through the Mac, then connectivity test.
#
# Usage from the Mac:
#   ssh root@172.16.42.1 'bash -s' < iphone-network.sh
set -e

ip route add default via 172.16.42.2 dev usb0 2>/dev/null || true

cat > /etc/resolv.conf <<'EOF'
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF

echo "=== Routes ==="
ip route

echo "=== Ping tests ==="
if ping -c 2 -W 3 1.1.1.1; then
    echo "IP connectivity OK"
else
    echo "FAIL: 1.1.1.1 unreachable — NAT on the Mac side is not working"
    exit 1
fi

if ping -c 2 -W 3 google.com >/dev/null 2>&1; then
    echo "DNS OK"
else
    echo "FAIL: DNS does not resolve (IP works, DNS broken)"
    exit 1
fi
