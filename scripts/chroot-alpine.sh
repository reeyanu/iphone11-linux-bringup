#!/bin/bash
# Upload an Alpine minirootfs into the running Linux on the iPhone,
# extract it into /mnt/alpine and chroot into it.
#
# The system runs from initramfs (RAM only!) — everything is lost on
# reboot, so this must be repeated after each boot.
#
# Usage:
#   ./chroot-alpine.sh /path/to/alpine-minirootfs-3.21-aarch64.tar.gz
#
# Then: ssh -t root@172.16.42.1 'chroot /mnt/alpine /bin/bash --login'
set -e

ROOTFS="${1:?usage: chroot-alpine.sh alpine-minirootfs-aarch64.tar.gz}"
[ -f "$ROOTFS" ] || { echo "no such file: $ROOTFS" >&2; exit 1; }

echo "=== Uploading rootfs ($(du -h "$ROOTFS" | cut -f1)) ==="
if ! scp -O "$ROOTFS" root@172.16.42.1:/root/rootfs.tar.gz 2>/dev/null; then
    cat "$ROOTFS" | ssh root@172.16.42.1 'cat > /root/rootfs.tar.gz'
fi

echo "=== Extracting + mounting ==="
ssh root@172.16.42.1 '
set -e
mkdir -p /mnt/alpine
cd /mnt/alpine
tar xzf /root/rootfs.tar.gz
rm /root/rootfs.tar.gz
mount -t proc proc /mnt/alpine/proc 2>/dev/null || true
mount -t sysfs sysfs /mnt/alpine/sys 2>/dev/null || true
mount --bind /dev /mnt/alpine/dev 2>/dev/null || true
'

echo "=== Done. Enter chroot: ==="
echo "  ssh -t root@172.16.42.1 'export TERM=xterm; chroot /mnt/alpine /bin/bash --login'"
cat <<'TIPS'

Notes:
- This device has little free RAM. Prefer `apk add <one pkg>` over big
  upgrades; use http:// mirrors if TLS is flaky:
      sed -i "s|https|http|g" /etc/apk/repositories
- Run long work inside `tmux` so a dropped SSH session does not kill it.
TIPS
