# Kernel patches

Patches on top of `HoolockLinux/linux` branch `t8030`.

| File | What it does | Use when |
|---|---|---|
| `0001-android-memfd-ashmem-shim-selinux-permissive.patch` | memfd/ashmem shim + selinux permissive boot-arg hack (partial Android prep; no USB configfs change) | Base Linux boot / Alpine; needed later for Android |
| `0002-pcie-apple-t8030-host-wifi-n104.patch` | Apple PCIe host controller support for T8030 + enable BCM4378 WiFi/BT on n104 (iPhone 11) | WiFi experiments (use with the `-wifi` DT variant) |
| `0003-android-full-usb-configfs-uevent-memfd-ashmem-shim-selinux.patch` | The fuller Android prep commit from the `t8030-android` branch: USB configfs uevent + memfd/ashmem shim + selinux permissive | Android device tree builds (alternative to 0001, do not apply both) |

Apply with:

```bash
git am 0001-*.patch
git am 0002-*.patch
```

Note: 0001 and 0003 overlap — pick one.

## Upstream references

The Android pieces come from AOSP common-patches:

- `ANDROID: usb: gadget: configfs: Add Uevent to notify userspace`
- `ANDROID: mm/memfd-ashmem-shim: Introduce shim layer`
- `ANDROID: mm: shmem: Use memfd-ashmem-shim ioctl handler`
- `HACK: selinux: Force permissive when androidboot.selinux=permissive`
  (https://github.com/LineageOS/android_kernel_virt_virtio/commit/a723c1431987aec6e44f5ef20c9424a95727adf8)
