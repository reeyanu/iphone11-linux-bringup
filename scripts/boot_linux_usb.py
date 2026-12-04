#!/usr/bin/env python3
"""Boot Linux via m1n1 proxy with USB-fix DTB.

Use t8030-n104-usbfix.dtb where USB nodes are renamed so m1n1
doesn't disable them during FDT preparation.
"""

import sys, pathlib
sys.path.append(str(pathlib.Path(__file__).resolve().parent / ".." / "m1n1" / "proxyclient"))

import argparse

parser = argparse.ArgumentParser(description='Linux loader with USB fix')
parser.add_argument('payload', type=pathlib.Path)
parser.add_argument('dtb', type=pathlib.Path)
parser.add_argument('initramfs', nargs='?', type=pathlib.Path)
parser.add_argument('-b', '--bootargs', type=str, default="loglevel=7 pmos.nosplash")
args = parser.parse_args()

from m1n1.setup import *

payload = args.payload.read_bytes()
dtb = args.dtb.read_bytes()
initramfs = args.initramfs.read_bytes() if args.initramfs else None

print(f'Setting boot args: "{args.bootargs}"')
p.kboot_set_chosen("bootargs", args.bootargs)

compressed_size = len(payload)
compressed_addr = u.malloc(compressed_size)
print(f"Loading kernel ({compressed_size} bytes) to 0x{compressed_addr:x}...")
iface.writemem(compressed_addr, payload, True)

dtb_addr = u.malloc(len(dtb))
print(f"Loading DTB ({len(dtb)} bytes) to 0x{dtb_addr:x}...")
iface.writemem(dtb_addr, dtb)

kernel_size = 512 * 1024 * 1024
kernel_base = u.memalign(2 * 1024 * 1024, kernel_size)
print(f"Kernel base: 0x{kernel_base:x}")

if initramfs:
    initramfs_base = u.memalign(65536, len(initramfs))
    print(f"Loading initramfs ({len(initramfs)} bytes) to 0x{initramfs_base:x}...")
    iface.writemem(initramfs_base, initramfs, True)
    p.kboot_set_initrd(initramfs_base, len(initramfs))

p.cpufreq_init()
p.smp_start_secondaries()

print("Preparing device tree...")
if p.kboot_prepare_dt(dtb_addr):
    print("DT prepare failed!")
    sys.exit(1)

iface.dev.timeout = 40
print("Decompressing kernel...")
kernel_size = p.gzdec(compressed_addr, compressed_size, kernel_base, kernel_size)
print(f"Decompressed: {kernel_size} bytes")
if kernel_size < 0:
    raise Exception("Decompression error!")

p.dc_cvau(kernel_base, kernel_size)
p.ic_ivau(kernel_base, kernel_size)

print("Booting Linux...")
daif = u.mrs(DAIF)
daif = 0xc0
u.msr(DAIF, daif)
print(f"DAIF: {daif:#x}")

p.kboot_boot(kernel_base)
iface.ttymode()
