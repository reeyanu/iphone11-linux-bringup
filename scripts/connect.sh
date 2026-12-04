#!/bin/bash
# Fast connect script - run immediately after boot_linux_usb.py
set +e

echo "=== Waiting for cu.usbmodem103 ==="
for i in $(seq 1 60); do
    if [ -e /dev/cu.usbmodem103 ]; then
        echo "Found at ${i}s"
        break
    fi
    sleep 0.5
done

if [ ! -e /dev/cu.usbmodem103 ]; then
    echo "cu.usbmodem103 never appeared"
    exit 1
fi

echo "=== Setting up en10 ==="
sudo ifconfig en10 172.16.42.2 netmask 255.255.255.0 up
ifconfig en10 | grep inet

echo "=== Testing ping ==="
ping -c 3 -t 2 172.16.42.1 &
PING_PID=$!

echo "=== Trying telnet (background) ==="
(sleep 2; echo "telnet 172.16.42.1 23 (in another term)") &

echo "=== Opening serial with cat ==="
# Use python for proper serial handling
python3 << 'PYEOF' &
import os, sys, select, termios, tty, time
fd = os.open('/dev/cu.usbmodem103', os.O_RDWR | os.O_NOCTTY)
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
