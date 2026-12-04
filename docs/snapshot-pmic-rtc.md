# Snapshot: t8030 + PMIC/RTC/Reboot (2026-10-26)

NEW FEATURES vs previous snapshot:
- Hardware RTC (rtc0 = PMIC RTC, rtc1 = SMC RTC)
- Automatic time sync from PMIC NVMEM (no manual date -s needed!)
- Linux can reboot/poweroff iPhone via macsmc-reboot
- PMU boot history accessible (shows past panics/errors)

Enabled CONFIG options:
- MFD_SIMPLE_MFD_SPMI (for apple,spmi-pmic)
- NVMEM_SIMPLE_MFD (for apple,pmic-nvmem)  
- RTC_DRV_APPLE_PMIC (for rtc@1100)

Boot: use Image-t8030-pmic.gz with same DTB and initramfs as previous snapshot.
