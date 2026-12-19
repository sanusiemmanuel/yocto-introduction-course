#!/usr/bin/env bash
# Build ~/iomico/hw04/initramfs.cpio.gz: the A3 initramfs + this homework's
# modules, /init with autoload, /etc/modules, /etc/modprobe.d, and test .ko files.
set -euo pipefail
H=$HOME/iomico/hw04
REL=6.18.67-v8-emmanuel-sanusi
R=$H/initramfs-root
rm -rf "$R"; cp -a $HOME/iomico/initramfs/root "$R"
rm -rf "$R/lib/modules/$REL"
cp -a $HOME/iomico/rootfs-staging/lib/modules/$REL "$R/lib/modules/"   # includes updates/ + new modules.dep
rm -f "$R/lib/modules/$REL/build"                                        # host symlink, useless on target
install -m 755 $H/initramfs-init "$R/init"
mkdir -p "$R/etc/modprobe.d" "$R/root"
cp $H/etc-modules "$R/etc/modules"
cp $H/modprobe.d-hello_emmanuel.conf "$R/etc/modprobe.d/hello_emmanuel.conf"
cp $H/hello/hello_emmanuel.ko $H/crashme/crashme.ko $H/crashme2/crashme2.ko "$R/root/"
# Checkpoint 1-2 test modules: the course-provided .ko (when you have it) and the stand-ins.
for k in $H/provided/*.ko $H/standin/mismatched-*.ko; do [ -f "$k" ] && cp "$k" "$R/root/"; done
(cd "$R" && find . -print0 | cpio --null -o -H newc --owner=0:0 --quiet | gzip -9 > $H/initramfs.cpio.gz)
ls -l $H/initramfs.cpio.gz
