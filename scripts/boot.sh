#!/bin/bash
# Boot Linux on iPhone 11 (A13 / T8030, n104ap) via the m1n1 proxy,
# from pwned DFU. Semi-tethered: the Mac feeds kernel/DTB/initramfs
# over USB every boot.
#
# Prerequisites:
#   1. iPhone in pwned DFU (e.g. Waveshare RP2350 flashed with usbliter8,
#      or any checkm8 payload for A13).
#   2. m1n1 iDevice fork cloned and venv created:
#        git clone https://github.com/HoolockLinux/m1n1
#        cd m1n1 && python3 -m venv venv && ./venv/bin/pip install -r requirements.txt
#   3. Built kernel Image.gz, DTB and initramfs (see README.md).
#
# Usage:
#   M1N1_DIR=/path/to/m1n1 ./boot.sh Image.gz dtb.dtb initramfs.gz [bootargs]
set -e

KERNEL="${1:?usage: boot.sh Image.gz dtb.dtb initramfs.gz [bootargs]}"
DTB="${2:?}"
INITRAMFS="${3:-}"
BOOTARGS="${4:-loglevel=4 pmos.nosplash panic=0 g_multi.file=/lun0.img g_multi.removable=1 clk_ignore_unused pd_ignore_unused}"

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
M1N1_DIR="${M1N1_DIR:-$REPO_DIR/../m1n1}"

if [ ! -d "$M1N1_DIR/proxyclient" ]; then
    echo "error: m1n1 not found at $M1N1_DIR (set M1N1_DIR=...)" >&2
    exit 1
fi

# Reuse the m1n1 venv if present, else fall back to the system python.
if [ -x "$M1N1_DIR/venv/bin/activate" ]; then
    # shellcheck disable=SC1091
    source "$M1N1_DIR/venv/bin/activate"
fi

M1N1DEVICE="${M1N1DEVICE:-$(ls /dev/cu.usbmodem* 2>/dev/null | head -n 1)}" \
PYTHONPATH="$M1N1_DIR/proxyclient" \
python3 "$REPO_DIR/scripts/boot_linux_usb.py" "$KERNEL" "$DTB" $INITRAMFS -b "$BOOTARGS"
