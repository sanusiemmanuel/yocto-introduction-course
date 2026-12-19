#!/usr/bin/env bash
# Boot the A3 kernel + the hw04 initramfs in QEMU (virt, arm64).
#   ./qemu-boot.sh                              interactive
#   ./qemu-boot.sh --auto LOG CMDFILE [EXTRA]   types each line of CMDFILE, logs the serial console
# EXTRA is appended to the kernel command line (e.g. "oops=panic").
set -euo pipefail
KDIR=${KDIR:-$HOME/iomico/linux/build}
IMAGE=$KDIR/arch/arm64/boot/Image
INITRD=${INITRD:-$HOME/iomico/hw04/initramfs.cpio.gz}
CMDLINE="console=ttyAMA0,115200 rdinit=/init ${4:-}"
QEMU=(qemu-system-aarch64 -M virt -cpu cortex-a72 -smp 4 -m 1G
      -kernel "$IMAGE" -initrd "$INITRD" -append "$CMDLINE"
      -display none -monitor none -serial stdio -no-reboot)
if [[ "${1:-}" == "--auto" ]]; then
  LOG=$2; CMDS=$3
  { sleep 20
    while IFS= read -r c; do echo "$c"; sleep 3; done < "$CMDS"
    sleep 5
  } | timeout 120 "${QEMU[@]}" 2>&1 | tr -d '\r' | tee "$LOG" || true
else
  exec "${QEMU[@]}"
fi
