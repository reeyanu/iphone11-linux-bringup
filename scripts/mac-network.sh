#!/bin/bash
# Mac side: bring up the USB gadget interface and enable internet sharing
# (NAT) so the iPhone can reach the internet through the Mac.
#
# Run AFTER the kernel has booted and usb0 appeared on the iPhone side
# (the g_multi gadget shows up on the Mac as enX).
#
# Usage: ./mac-network.sh [gadget-interface] [internet-interface]
#   default: en10 (gadget), en0 (internet)
set -e

GADGET_IF="${1:-en10}"
INTERNET_IF="${2:-$(route get default 2>/dev/null | awk '/interface:/{print $2}')}"

echo "=== Waiting for $GADGET_IF (plug the gadget interface in) ==="
for i in $(seq 1 60); do
    if ifconfig "$GADGET_IF" >/dev/null 2>&1; then
        echo "Found $GADGET_IF"
        break
    fi
    sleep 1
done
ifconfig "$GADGET_IF" >/dev/null 2>&1 || { echo "$GADGET_IF never appeared" >&2; exit 1; }

echo "=== Configuring $GADGET_IF (Mac side: 172.16.42.2) ==="
sudo ifconfig "$GADGET_IF" 172.16.42.2 netmask 255.255.255.0 up

echo "=== Ping test (iPhone answers as 172.16.42.1 after ~15s) ==="
for i in $(seq 1 15); do
    if ping -c 1 -t 2 172.16.42.1 >/dev/null 2>&1; then
        echo "iPhone reachable!"
        break
    fi
    sleep 2
done

echo "=== Enabling NAT via $INTERNET_IF ==="
sudo sysctl -w net.inet.ip.forwarding=1
echo "nat on $INTERNET_IF from 172.16.42.0/24 to any -> $INTERNET_IF" | sudo pfctl -ef -
echo "Done. On the iPhone side run scripts/iphone-network.sh (via ssh)."
