# Linux on iPhone 11 (A13 / T8030)

Semi-tethered Linux boot for the iPhone 11 (`n104ap`, Apple A13 Bionic / T8030),
based on [HoolockLinux](https://github.com/HoolockLinux) (Linux + m1n1 iDevice
fork). The kernel is loaded from a computer over USB into a checkm8-pwned
device — no persistent modification of the device is required or performed.

> **Status: working.** Display, USB (DWC2 gadget), USB networking + SSH,
> hardware RTC, PMIC, battery, reboot/poweroff from Linux, and a full
> Alpine Linux chroot environment. WiFi (BCM4378) is work-in-progress.

---

## What works

| Feature | Status | Notes |
|---|---|---|
| Display (framebuffer) | ✅ | simpledrm, console on the panel |
| USB | ✅ | DWC2 controller, gadget mode (m1n1 loads the DTB with DWC3 disabled) |
| USB networking (g_multi) | ✅ | SSH into the phone at `172.16.42.1` |
| PMIC / SPMI | ✅ | `apple,spmi-pmic`, battery info |
| Hardware RTC | ✅ | `rtc0` = PMIC RTC, `rtc1` = SMC RTC; time syncs automatically |
| Reboot / poweroff from Linux | ✅ | via `macsmc-reboot` |
| WiFi (BCM4378) | 🚧 | PCIe host added, needs firmware extracted from your device |
| NVMe / internal storage | 🚧 | controller present in DT, WIP |
| Alpine chroot | ✅ | RAM-only (initramfs), lost on reboot |

---

## Repository layout

```
dts/       Device Tree sources for iPhone 11 (T8030)
configs/   kernel .config used for the working Image
patches/   kernel patches on top of HoolockLinux t8030 branch
scripts/   boot / network / rootfs scripts (macOS host)
docs/      notes and status snapshots
```

Nothing in this repository is extracted from Apple firmware. Firmware files
must be obtained from **your own device** — see
[Firmware](#firmware-no-proprietary-blobs-in-this-repo).

---

## Requirements

- iPhone 11 (A13 / T8030). Other T8030 devices (iPhone 11 Pro/Max, etc.)
  should be close, but the DT here is n104-specific.
- A computer running macOS or Linux (scripts are written for macOS).
- A way into **pwned DFU**: this project used a Waveshare RP2350 board
  flashed with [usbliter8](https://github.com/JoshAtticus/usbliter8)
  (`usbliter8.waveshare_rp2350_usb_a.uf2`), plugged straight into the phone's
  Lightning port. Any A13 pwned-DFU tool works too (e.g. `gaster`, `ipwndfu`).
- USB-C / Lightning cable.

---

## 1. Kernel build

```bash
git clone -b t8030 https://github.com/HoolockLinux/linux
cd linux

# Apply the patches from patches/ (see patches/README for details):
git am /path/to/this/repo/patches/0001-android-memfd-ashmem-shim-selinux-permissive.patch
git am /path/to/this/repo/patches/0002-pcie-apple-t8030-host-wifi-n104.patch
# (0003 is an alternative, more complete version of 0001 — use either one)

# Kernel config (PMIC/RTC enabled):
cp /path/to/this/repo/configs/t8030-n104.config .config
make ARCH=arm64 olddefconfig
make -j$(nproc) ARCH=arm64 Image dtbs
```

Key `CONFIG_` options that make PMIC/RTC work:

```
CONFIG_MFD_SIMPLE_MFD_SPMI=y     # apple,spmi-pmic
CONFIG_NVMEM_SIMPLE_MFD=y        # apple,pmic-nvmem
CONFIG_RTC_DRV_APPLE_PMIC=y      # rtc@1100 (PMIC RTC)
```

The result is `arch/arm64/boot/Image` (gzip it: `Image.gz`).

## 2. Device Tree

Two ready-to-use DT sources are included:

- **`dts/t8030-n104-usb-dwc2.dts`** — the main working variant. DWC3 is
  disabled, a DWC2 OTG node (`apple,t8030-dwc2`) is added, and the USB
  phy/IOMMU nodes are renamed so that m1n1 does not disable them while
  preparing the FDT. This is the DTB that all working boots used
  (byte-identical to the tested binary).
- **`dts/t8030-n104-usb-dwc2-wifi.dts`** — same, plus PCIe/WiFi enabled.
  **Set your own MAC address** in `wifi@0,0` / `local-mac-address` — the
  value in the file is zeroed on purpose.

Build (host dtc is enough, no kernel build needed):

```bash
dtc -I dts -O dtb -o t8030-n104-usb-dwc2.dtb dts/t8030-n104-usb-dwc2.dts
```

The stock kernel-tree variant (`dts/t8030-n104.dts` + includes) is included
for reference/upstreaming; it enables DWC3 and lacks the DWC2 node, so it
does **not** work for USB boots as-is.

## 3. initramfs

The tested setup is a small postmarketOS-style initramfs with an SSH dropbear
server and gadget networking (`g_multi`). Any minimal aarch64 initramfs that
brings up the USB gadget works. Build your own or use a pmOS initramfs; the
rootfs itself is uploaded later over SSH (see step 6), so the initramfs can
stay tiny (~8 MB).

## 4. m1n1

Clone the iDevice fork of m1n1 and set up the proxy client:

```bash
git clone https://github.com/HoolockLinux/m1n1
cd m1n1
python3 -m venv venv
./venv/bin/pip install -r requirements.txt
```

## 5. Boot

Put the phone into pwned DFU (hard reset → boot to lock screen → plug in the
RP2350 with usbliter8 → it enters pwned DFU → connect the phone directly to
the computer), then:

```bash
export M1N1DEVICE=$(ls /dev/cu.usbmodem* | head -n 1)
./scripts/boot.sh Image.gz t8030-n104-usb-dwc2.dtb initramfs.gz
```

`scripts/boot.sh` is a thin wrapper over `scripts/boot_linux_usb.py`; the
equivalent raw command is:

```bash
source ../m1n1/venv/bin/activate
M1N1DEVICE=/dev/cu.usbmodemXXX PYTHONPATH=../m1n1/proxyclient \
python3 scripts/boot_linux_usb.py \
    Image.gz t8030-n104-usb-dwc2.dtb initramfs.gz \
    -b "loglevel=4 pmos.nosplash panic=0 g_multi.file=/lun0.img g_multi.removable=1 clk_ignore_unused pd_ignore_unused"
```

`dmesg` appears on the phone display during boot.

## 6. Network + shell

On the Mac (wait for the gadget interface, then configure it):

```bash
./scripts/connect.sh          # waits for /dev/cu.usbmodemXXX, brings up en10
./scripts/mac-network.sh      # + NAT so the phone gets internet through the Mac
```

On the phone (from the Mac):

```bash
ssh root@172.16.42.1          # password: root
```

Then give the phone internet (default route + DNS through the Mac):

```bash
ssh root@172.16.42.1 'bash -s' < scripts/iphone-network.sh
```

## 7. Alpine chroot

The running system is RAM-only — everything below is lost on reboot.

```bash
# Get Alpine: https://alpinelinux.org/downloads/ (aarch64 "mini root filesystem")
./scripts/chroot-alpine.sh alpine-minirootfs-3.21-aarch64.tar.gz

# Enter it:
ssh -t root@172.16.42.1 'export TERM=xterm; chroot /mnt/alpine /bin/bash --login'
```

Inside the chroot: `apk add` works over the NAT'd internet. This device has
little free RAM — install packages one at a time, and run long sessions in
`tmux` so a dropped SSH connection doesn't kill them.

---

## Firmware (no proprietary blobs in this repo)

This repository intentionally contains **no firmware extracted from Apple
software**. Depending on the feature you want, extract these from **your own
device / your own IPSW**:

| Feature | Files needed | Where they come from |
|---|---|---|
| WiFi / Bluetooth (BCM4378) | `brcm/brcmfmac4378*-*.bin`, `.clm_blob`, nvram text | Extracted from your device's firmware (see below) |
| SMC / other coprocessors | firmware loaded by m1n1/DT | Extracted from your device |

Practical ways to extract:

- `ipsw` CLI tool — download your exact IPSW and extract needed files:
  `ipsw extract <ipsw> --dyld` / per-kext extraction.
- `hKernelFWExtractor` (HoolockLinux) — pulls firmware out of the running
  XNU kernel on a jailbroken device.
- See the [HoolockLinux docs](https://github.com/HoolockLinux/docs) for the
  detailed firmware workflow.

> **Do not distribute builds that include Apple firmware files — it
> violates Apple's EULA.**

---

## Android

An Android device tree for this platform is available as a separate project
("android_device_apple_snowcastle" — search GitHub for `snowcastle apple`),
built on top of the same HoolockLinux kernel + m1n1 approach. See that
project's README for LineageOS build instructions, kernel patch requirements
(`ANDROID: usb: gadget: configfs: Add Uevent`, `memfd-ashmem-shim`,
selinux-permissive hack — patch `0003` in this repo is a start on those)
and partitioning schemes (APFS volume vs repartitioned normal partitions).

---

## Credits

- [HoolockLinux](https://github.com/HoolockLinux) — Linux and m1n1 ports for Apple iDevices
- [Asahi Linux / m1n1](https://github.com/AsahiLinux/m1n1) — the base for m1n1
- warp32767 — DWC2 OTG fixes for T8030
- Android kernel patches from `android-mainline` (Google common-patches)
- postmarketOS — initramfs base

Everything here is GPL-2.0 where kernel sources/patches are concerned;
scripts are provided as-is for your own legally-owned device.
