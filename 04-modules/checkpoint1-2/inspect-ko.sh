#!/usr/bin/env bash
# Checkpoint 1: inspect a kernel module you were handed, WITHOUT loading it.
#   ./inspect-ko.sh some.ko [KDIR]
# Compares its vermagic with the kernel tree you build for (default: your A3 tree).
set -euo pipefail
KO=${1:?usage: $0 file.ko [KDIR]}
KDIR=${2:-$HOME/iomico/linux/build}
echo "== file";            file "$KO"
echo "== modinfo";         modinfo "$KO"
echo "== the raw .modinfo section (where all of that text physically lives)"
aarch64-linux-gnu-readelf -S -W "$KO" | grep -E 'modinfo|__versions|this_module'
aarch64-linux-gnu-objcopy -O binary --only-section=.modinfo "$KO" /dev/stdout | tr '\0' '\n' | grep -v '^$'
echo "== symbol CRCs it expects (__versions, first 5)"
aarch64-linux-gnu-objcopy -O binary --only-section=__versions "$KO" /dev/stdout 2>/dev/null \
  | strings -n 3 | head -5 || echo "(none: built without CONFIG_MODVERSIONS)"
echo "== built for:   $(modinfo -F vermagic "$KO")"
echo "== my kernel:   $(cat "$KDIR/include/config/kernel.release")   (on the board: uname -r)"
