#!/usr/bin/env bash
# Boot the bcm2711_defconfig kernel under QEMU's generic "virt" arm64 machine,
# with a BusyBox initramfs as the whole root filesystem.
#
#   ./qemu-boot.sh                  interactive: type commands, "poweroff -f" to quit
#   ./qemu-boot.sh --auto LOGFILE   non-interactive: runs the evidence commands,
#                                   then powers off; serial output goes to LOGFILE
set -euo pipefail
KDIR=${KDIR:-$HOME/iomico/linux/build}
IMAGE=${IMAGE:-$KDIR/arch/arm64/boot/Image}
INITRD=${INITRD:-$HOME/iomico/initramfs/initramfs.cpio.gz}
# virt has a PL011 UART called ttyAMA0; there is no "serial0" alias as on the Pi.
CMDLINE=${CMDLINE:-"console=ttyAMA0,115200 rdinit=/init"}

QEMU=(qemu-system-aarch64 -M virt -cpu cortex-a72 -smp 4 -m 1G
      -kernel "$IMAGE" -initrd "$INITRD" -append "$CMDLINE"
      -display none -monitor none -serial stdio -no-reboot)

if [[ "${1:-}" == "--auto" ]]; then
  LOG=${2:?log file}
  { sleep 25
    for c in 'uname -a' 'cat /proc/version' 'cat /proc/cmdline' \
             'dmesg | head -n 5' 'uname -m; nproc; free -m' \
             'modinfo configs | grep -E "^(filename|vermagic)"' \
             'modprobe configs && lsmod' \
             'zcat /proc/config.gz | grep -E "^CONFIG_(LOCALVERSION|ARCH_BCM2835)="' \
             'poweroff -f'; do
      echo "$c"; sleep 2
    done
  } | "${QEMU[@]}" 2>&1 | tr -d '\r' | tee "$LOG"
else
  exec "${QEMU[@]}"
fi
