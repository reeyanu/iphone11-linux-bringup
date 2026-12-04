#!/bin/bash
# Fast connect script - run immediately after boot_linux_usb.py
#
# Usage: ./connect.sh [serial-device] [network-interface]
#   Serial device defaults to $USB_SERIAL, else the first /dev/cu.usbmodem*.
#   Network interface defaults to $GADGET_IF, else en10.
set +e

SERIAL_DEV="${1:-${USB_SERIAL:-$(ls /dev/cu.usbmodem* 2>/dev/null | head -n 1)}}"
GADGET_IF="${2:-${GADGET_IF:-en10}}"

if [ -z "$SERIAL_DEV" ]; then
    echo "No /dev/cu.usbmodem* found. Plug in the phone or set USB_SERIAL=/dev/cu.usbmodemXXX" >&2
    exit 1
fi
echo "=== Waiting for $SERIAL_DEV ==="
for i in $(seq 1 60); do
    if [ -e "$SERIAL_DEV" ]; then
        echo "Found at ${i}s"
        break
    fi
    sleep 0.5
done

if [ ! -e "$SERIAL_DEV" ]; then
    echo "$SERIAL_DEV never appeared"
    exit 1
fi

echo "=== Setting up $GADGET_IF ==="
sudo ifconfig "$GADGET_IF" 172.16.42.2 netmask 255.255.255.0 up
ifconfig "$GADGET_IF" | grep inet

echo "=== Testing ping ==="
ping -c 3 -t 2 172.16.42.1 &
PING_PID=$!

echo "=== Trying telnet (background) ==="
(sleep 2; echo "telnet 172.16.42.1 23 (in another term)") &

echo "=== Opening serial with cat ==="
# Use python for proper serial handling
SERIAL_DEV="$SERIAL_DEV" python3 << 'PYEOF' &
import os, sys, select, termios, tty, time
fd = os.open(os.environ['SERIAL_DEV'], os.O_RDWR | os.O_NOCTTY)
# Set raw mode
attrs = termios.tcgetattr(fd)
tty.setraw(fd)
# Send newlines to trigger prompt
os.write(fd, b'\n\n')
time.sleep(1)
# Send some commands
os.write(fd, b'echo HELLO_FROM_MAC\n')
time.sleep(1)
os.write(fd, b'ip -4 addr show\n')
time.sleep(1)
os.write(fd, b'ls /sys/class/net/\n')
time.sleep(1)
# Read for 10 seconds
start = time.time()
while time.time() - start < 10:
    r, _, _ = select.select([fd], [], [], 0.5)
    if r:
        try:
            data = os.read(fd, 4096)
            sys.stdout.buffer.write(data)
            sys.stdout.flush()
        except OSError as e:
            print(f"\nread error: {e}")
            break
os.close(fd)
PYEOF
PY_PID=$!

wait $PING_PID
wait $PY_PID 2>/dev/null

echo "=== DONE ==="
