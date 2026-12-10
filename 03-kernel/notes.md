# notes.md — Linux kernel built from source (tag hw03-kernel)

## Summary
- **Kernel tree:** Raspberry Pi downstream tree, `https://github.com/raspberrypi/linux`, branch **`rpi-6.18.y`**,
  commit `7e257d16dc8d2e5e9816852921b95f2d70df730f` (10 Dec 2026), kernel version **6.18.67**.
  No branch/tag was filled in on my copy of the assignment, so I used `rpi-6.18.y`, the repository's default (long-term) branch.
  I will rebuild on another branch if one is assigned to me.
- **Config:** `bcm2711_defconfig`, with only one change: `CONFIG_LOCALVERSION="-v8"` → **`"-v8-emmanuel-sanusi"`**.
- **Toolchain:** Ubuntu 26.04 `aarch64-linux-gnu-gcc` 15.2.0, GNU ld 2.46. Host: x86_64, 8 threads.
- **Build:** `Image`, 1938 modules, DTBs and overlays. Exit status 0, **0 warnings**, 2027 s (34 min).
- **Result:** booted under `qemu-system-aarch64 -M virt` with a BusyBox initramfs I built.
  `uname -r` = **`6.18.67-v8-emmanuel-sanusi`**.
- **Hardware:** I have a Raspberry Pi **3 B+**, not a Pi 4, and it is not with me this week. Checkpoints 1–4 and 6 are done
  under QEMU as the assignment allows; checkpoint 5 (SD-card deployment) is prepared but not run on the board (see the end).

## Deliverables in this folder
| # | File | Content |
|---|------|---------|
| 1 | `uname-a.txt` | `uname -a` from the running kernel |
| 2 | `proc-version.txt` | `cat /proc/version` |
| 3 | `proc-cmdline.txt` | `cat /proc/cmdline` |
| 4 | `serial-boot-qemu.log` | complete serial console log: from `Booting Linux` to the shell prompt, then the evidence commands and power-off |
| 5 | `Image`, `Image.sha256` | the kernel I built and its SHA-256: `b820631eab10cd5bd5a96eadeeab977f1d7c08a71f085f979a54833d5d0ed186` |
| 6 | `notes.md` | this file |
| – | `kernel.config` | the exact `.config` that was compiled |
| – | `build-kernel.log` | full build log, with header (date, compiler, commit, command) and `Build exit status: 0` |
| – | `qemu-boot.sh` | how to reproduce the boot (interactive, or `--auto LOG`) |
| – | `initramfs-init`, `busybox.config` | the `/init` script and BusyBox config of my initramfs |

## Checkpoint 1 — the right source
A Raspberry Pi needs the **vendor/downstream** tree (`raspberrypi/linux`) for a complete system. Mainline supports the BCM2711
basics, but the Pi tree carries what is not (or not yet) upstream: the firmware mailbox interface, VideoCore/vc4 display tweaks,
camera and codec drivers, many device-tree overlays, and the exact defconfigs Raspberry Pi OS ships. It also matches the firmware
that loads it. Mainline is better for long-term upstream work; for "boot this board with everything working", use the vendor tree.
The page that answers most of this homework is Raspberry Pi's documentation, *The Linux kernel → Build the kernel*.

```
git clone --depth=1 --branch rpi-6.18.y https://github.com/raspberrypi/linux.git   # 284 MB .git, 1.7 GB checkout, ~1.5 min
```

## Checkpoint 2 — configure
The baseline is `arch/arm64/configs/bcm2711_defconfig`. Per the Raspberry Pi docs, the same 64-bit config (`kernel8.img`) serves the
Pi 3, 3+, Zero 2 W, 4, 400 and CM4, so it also fits my Pi 3 B+. `make bcm2711_defconfig` does not compile anything: it expands that
short file (only the non-default choices) into a complete `.config`, resolving every other symbol to its default and its dependencies.

```
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
make O=build bcm2711_defconfig
make O=build menuconfig            # to explore: / searches a symbol (e.g. LOCALVERSION) and shows help, deps, location
```

**How I verified the config before compiling:**
- `grep '^CONFIG_LOCALVERSION=' build/.config`;
- `diff` against a saved copy of the defconfig output, which showed exactly one line changed;
- `make O=build LOCALVERSION= prepare && cat build/include/config/kernel.release` → `6.18.67-v8-emmanuel-sanusi`. This shows the
  final version string in seconds, without the hour-long build.

## Checkpoint 3 — make it mine
The symbol is `CONFIG_LOCALVERSION` (*General setup → Local version - append to kernel release*). The defconfig sets it to `"-v8"`.
It is a plain string that *replaces*, so I kept `-v8` and extended it:
```
./scripts/config --file build/.config --set-str LOCALVERSION "-v8-emmanuel-sanusi"
make O=build olddefconfig
```

## Checkpoint 4 — cross-compile
`ARCH=arm64` (which `arch/` subtree and which defconfigs) and `CROSS_COMPILE=aarch64-linux-gnu-` (the prefix put before `gcc`, `ld` ...).
```
make O=build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- LOCALVERSION= -j8 Image modules dtbs 2>&1 | tee build-kernel.log
```
The three kinds of output, and where they land:
| Output | Where (under `build/`) |
|---|---|
| kernel image | `arch/arm64/boot/Image` (25.6 MB, uncompressed) |
| modules (1938, `.ko.xz`) | next to their sources, e.g. `kernel/configs.ko.xz`; collected by `modules_install` |
| device trees + overlays | `arch/arm64/boot/dts/broadcom/*.dtb` (`bcm2711-rpi-4-b.dtb`, `bcm2710-rpi-3-b-plus.dtb` ...), `arch/arm64/boot/dts/overlays/*.dtbo` (388) |

**Checking it is arm64 without booting:**
`file build/arch/arm64/boot/Image` → `Linux kernel ARM64 boot executable Image, little-endian, 4K pages`.

## Checkpoint 5 — deploy (prepared; board not available)
- **Boot partition (FAT32):** `Image` (as `kernel8.img`, or loaded by name from U-Boot), the board's `.dtb`, and `overlays/`.
  It must be FAT because the GPU firmware (`bootcode.bin`/`start*.elf`) and U-Boot's `fatload` only read FAT. The firmware is
  tiny code in a ROM/GPU with no ext4 driver.
- **Root partition (ext4):** the root filesystem, including `/lib/modules/<release>/`.
- Modules: `make modules_install` with `INSTALL_MOD_PATH=<mounted rootfs>`. I ran it into a staging folder:
  ```
  make O=build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- LOCALVERSION= INSTALL_MOD_PATH=$HOME/iomico/rootfs-staging modules_install
  ```
  `DEPMOD` ran (`kmod` is installed), producing `lib/modules/6.18.67-v8-emmanuel-sanusi/modules.dep` with 1938 entries.
  I put those modules into my initramfs and proved under QEMU that they match the kernel (see Checkpoint 6).

## Checkpoint 6 — boot and evidence (QEMU `virt`)
```
qemu-system-aarch64 -M virt -cpu cortex-a72 -smp 4 -m 1G \
  -kernel build/arch/arm64/boot/Image -initrd initramfs.cpio.gz \
  -append "console=ttyAMA0,115200 rdinit=/init" -display none -monitor none -serial stdio
```
Answers to the two "not obvious" questions:
- **Smallest thing to run:** `-initrd` with an initramfs, a gzip'd `cpio` archive the kernel unpacks into RAM as its root filesystem.
  Mine has a statically linked arm64 BusyBox 1.38.0 (cross-compiled: `make defconfig`, then `CONFIG_STATIC=y`; `CONFIG_TC` off, see
  problems), an `/init` script that mounts `/proc`, `/sys`, `/dev` and starts a shell, plus this build's modules.
  Static matters: the initramfs has no `/lib/ld-linux-aarch64.so.1` and no libc, so a dynamic binary could not start.
- **Console:** `virt` has a PL011 UART called **`ttyAMA0`**. The Pi's `serial0` alias comes from the Pi's device tree, which `virt` does not have.

Evidence (also in the three `.txt` files and the log):
```
uname -a          Linux (none) 6.18.67-v8-emmanuel-sanusi #1 SMP PREEMPT Thu Dec 10 19:08:14 WAT 2026 aarch64 GNU/Linux
/proc/version     ... (aarch64-linux-gnu-gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0, GNU ld (GNU Binutils for Ubuntu) 2.46) ...
/proc/cmdline     console=ttyAMA0,115200 rdinit=/init
dmesg | head      "Kernel command line: console=ttyAMA0,115200 rdinit=/init" appears in the log
modinfo configs   vermagic: 6.18.67-v8-emmanuel-sanusi SMP preempt mod_unload modversions aarch64
modprobe configs  loaded; /proc/config.gz then shows CONFIG_LOCALVERSION="-v8-emmanuel-sanusi"
```
`(none)` is the hostname: my initramfs never sets one.

## What broke, and how I fixed it
1. **A `+` at the end of the version.** After setting the marker, `kernel.release` read `6.18.67-v8-emmanuel-sanusi+`.
   `scripts/setlocalversion` appends `+` when `CONFIG_LOCALVERSION_AUTO` is off and the source is not exactly at a release tag,
   which a shallow branch clone never is. Then `uname -r` would *not* end with my marker. Fix: pass an empty `LOCALVERSION=` on
   every `make` line (build *and* `modules_install`, so the module directory name matches). Before it, I also saw that
   `make kernelrelease` showed the old `-v8`: the value is cached in `include/config/kernel.release` until the next `prepare`.
2. **Modules installed in the wrong place.** `INSTALL_MOD_PATH=../rootfs-staging` ended up in `linux/rootfs-staging`: with `O=build`,
   make runs from inside `build/`, so relative paths shift. Fix: always use an absolute path.
3. **First background clone "failed" instantly.** The log folder I redirected to had been deleted, so the shell could not open the
   file and git never ran. Fix: keep logs in `~/iomico/logs/`.
4. **BusyBox `tc` applet** (traffic control) is known to fail to compile against recent kernel headers (it uses removed CBQ
   definitions). I disabled `CONFIG_TC` pre-emptively; I don't need it in an initramfs. BusyBox then built cleanly.
5. **`Invalid ELF header magic: != ELF` during `modprobe`.** Not an error in the end: BusyBox first passed the compressed `.ko.xz` to
   the kernel, which cannot decompress modules itself (`CONFIG_MODULE_DECOMPRESS` is not set), then decompressed it in userspace
   and loaded it. `lsmod` shows `configs` loaded.
6. **ESP-IDF's Python on my PATH** (from earlier homework) — all builds run in a clean environment
   (`env -i HOME=$HOME PATH=/usr/local/bin:/usr/bin:/bin ...`) so only system tools are used.
7. `libelf-dev` is not installed on my host; the arm64 build did not need it (no objtool/BTF in this config), so I left it.

## Stretch goal — 9600 vs 115200 baud (reasoned on paper; QEMU does not emulate baud timing)
- Serial at 8N1 sends 10 bits per character: 115200 baud ≈ 11 520 chars/s, 9600 baud = 960 chars/s.
- My log up to the shell prompt is 12 037 bytes → about **1.0 s** of transmission at 115200 and **12.5 s** at 9600: roughly
  **11.5 s slower**, about 12x more time on the console.
- Why boot time is affected at all: `printk` writes to the console *synchronously* during early boot — the CPU waits for the UART
  FIFO (a few bytes deep) to drain before continuing. With a slow UART, the kernel spends its time waiting on the serial line.
- Production device that must keep logs: keep the messages in the kernel ring buffer / persistent storage but print less to
  the slow console (`quiet` or `loglevel=3` on the cmdline), keep the console at a high baud rate, or use `pstore`/ramoops to save
  logs across reboots; collect them with `dmesg`/journald afterwards instead of streaming everything over the UART during boot.
  (Newer kernels also move console printing to a separate thread, "nbcon", which reduces this stall.)

## At home: the real board (Pi 3 B+)
The same `Image` runs on my Pi 3 B+. On the SD card from Assignment 2 (FAT partition) I will add `Image` and
`bcm2710-rpi-3-b-plus.dtb`, create an ext4 root partition, put the modules there with `modules_install INSTALL_MOD_PATH=...`, and boot
from U-Boot:
```
fatload mmc 0:1 ${kernel_addr_r} Image
fatload mmc 0:1 ${fdt_addr_r} bcm2710-rpi-3-b-plus.dtb
setenv bootargs "console=serial0,115200 root=/dev/mmcblk0p2 rootfstype=ext4 rootwait"
booti ${kernel_addr_r} - ${fdt_addr_r}
```
Then I will add `serial-boot-rpi3.log`, re-run the measurement for the stretch goal, and update the tag.

## Reproduce
```
./qemu-boot.sh                       # interactive (poweroff -f to quit)
./qemu-boot.sh --auto boot.log       # non-interactive, writes the log
sha256sum -c Image.sha256
```
