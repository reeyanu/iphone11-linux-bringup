# Snapshot: Track 1 — Wi-Fi BCM4378 (2026-10-31)

CHANGES vs BACKUP-2026-10-26-pmic-rtc (which is the base; keep it untouched):

1. Image-t8030-wifi.gz — kernel 7.2.0-rc1 rebuilt with:
   - CONFIG_PCIE_APPLE=y (host driver, apple,t8030-pcie hw_info added to
     drivers/pci/controller/pcie-apple.c: t8030_hw clone of t8103 with
     PORT_MSIADDR/PORT_REFCLK/PORT_PERST/PORT_RID2SID gen-1 offsets)
   - CONFIG_PCIE_APPLE_MSI_DOORBELL_ADDR=0xfffff000
   - CONFIG_CFG80211=y, CONFIG_BRCMFMAC=y (built-in, BRCMUTIL=y)
   - CONFIG_RFKILL=y (MANDATORY: BRCMFMAC->CFG80211 -> "depends on RFKILL ||
     !RFKILL", which evaluates to m when RFKILL=m and demotes both to modules)
   - CONFIG_NETFILTER_XT_{TARGET,MATCH}_TCPMSS=n (case-collision of
     xt_TCPMSS.c / xt_tcpmss.c breaks kbuild on macOS CI-FS; not needed)
   (nothing else changed; 16K pages config untouched)
2. t8030-n104-dwc2-v4-wifi.dtb — binary-patched from the WORKING
   t8030-n104-dwc2-v4-nonvme.dtb (dwc2-otg usb node + dwc3 disabled +
   nvme disabled preserved exactly; those fixes are not in git sources):
   - pcie_dart2 (iommu@603008000) status=okay
   - pcie0 (pcie@610000000) status=okay
   - port02 (pci@2,0): bus-range=<1 1>, wifi0 (pci14e4,4425),
     bluetooth0 (pci14e4,5f69), brcm,board-type="apple,moana"
   - local-mac-address = [88 a9 b7 41 2c 3c]  (real iPhone 11 Wi-Fi MAC,
     provided by user 2026-10-31; bluetooth local-bd-address placeholder)
3. initramfs-wifi.gz — same pmOS Alpine initramfs + /lib/firmware/brcm/:
   - brcmfmac4378b1-pcie.bin           <- DEXT moana.trx   (md5 31b6d3a6)
   - brcmfmac4378b1-pcie.txt           <- P-moana_M-GODF_V-m__m-4.3.txt (ccode=XZ)
   - brcmfmac4378b1-pcie.clm_blob      <- moana.clmb
   - brcmfmac4378b1-pcie.txcap_blob    <- moana.txcb
   - + same 4 files as ".apple,moana" variants (board-type match)
   All 16 empty dirs restored (dev/proc/sys/tmp/run/var/root/mnt/sysroot...).

Kernel/board source changes (committed to Hoolock-linux tree):
- drivers/pci/controller/pcie-apple.c: t8030_hw + "apple,t8030-pcie" in of_match
- arch/arm64/boot/dts/apple/t8030-n104.dts: pcie wifi/bt block appended
Build: docker image hoolock-build:clang19 (debian:trixie + clang/lld/llvm-19),
  make olddefconfig LLVM=1 && make -j4 LLVM=1 Image dtbs modules
  (-j unbounded / -j8 OOM-kills inside the 8 GB OrbStack VM: Error 137)

Boot (same as before):
  cd /Users/reeyanu/Documents/PongoOS_project/remote_boot && \
  source ../m1n1/venv/bin/activate && \
  M1N1DEVICE=/dev/cu.usbmodemG0NC265DN7351 PYTHONPATH=../m1n1/proxyclient \
  python3 boot_linux_usb.py snapshots/BACKUP-2026-10-31-wifi/Image-t8030-wifi.gz \
    snapshots/BACKUP-2026-10-31-wifi/t8030-n104-dwc2-v4-wifi.dtb \
    snapshots/BACKUP-2026-10-31-wifi/initramfs-wifi.gz \
    -b "loglevel=4 pmos.nosplash panic=0"

Expected success signs:
- dmesg: "apcie port ... link up" / brcmfmac: Broadcom 4378 (rev ...), 
- "Direct firmware load for brcm/brcmfmac4378b1-pcie...bin" loads OK,
- SSH in (root@172.16.42.1) -> `ip link` shows wlan0 (may be random MAC),
  `dmesg | grep -iE "brcmf|wlan"`.
