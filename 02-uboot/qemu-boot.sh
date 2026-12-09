#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Boot the U-Boot built for this homework in QEMU's emulated Raspberry Pi 3 B,
# with a virtual SD card laid out exactly like the real one
# (MS-DOS partition table, one FAT32 partition holding the boot files).
#
# Needs: qemu-system-arm, mtools, parted, dosfstools (all from apt).
# Usage: ./qemu-boot.sh [path-to-rpi3-boot-folder] [path-to-u-boot-build-dir]
# ---------------------------------------------------------------------------
set -euo pipefail

BOOT_DIR=${1:-$HOME/iomico/rpi3-boot}      # the files that go on the SD card
UBOOT_BUILD=${2:-$HOME/iomico/u-boot/build}
IMG=${IMG:-/tmp/rpi3-sd.img}

# 1. A 64 MiB image file (QEMU wants SD sizes that are a power of two).
rm -f "$IMG"
truncate -s 64M "$IMG"

# 2. Same partitioning as Task 2.4: MBR label, one FAT32 partition from 1 MiB.
parted -s "$IMG" mklabel msdos mkpart primary fat32 1MiB 100%

# 3. Format that partition and copy the boot files into it (mtools works on
#    the image directly; "@@1M" means "the filesystem starts 1 MiB in").
mformat -i "$IMG"@@1M -F -v BOOT ::
mcopy   -i "$IMG"@@1M -s "$BOOT_DIR"/* ::
mdir    -i "$IMG"@@1M -/ ::

# 4. Boot. QEMU does not run the GPU firmware (bootcode.bin/start.elf), so it
#    loads u-boot.bin itself (-kernel) and hands over the device tree (-dtb),
#    which is the job start.elf does on real hardware. QEMU emulates a Pi 3 B,
#    so we give it the 3 B device tree. The second serial port (-serial stdio
#    after -serial null) is the mini UART, the default console without the
#    disable-bt overlay (QEMU does not apply config.txt overlays).
exec qemu-system-aarch64 -M raspi3b \
    -kernel "$UBOOT_BUILD/u-boot.bin" \
    -dtb    "$UBOOT_BUILD/arch/arm/dts/bcm2837-rpi-3-b.dtb" \
    -drive  file="$IMG",if=sd,format=raw \
    -display none -serial null -serial stdio
