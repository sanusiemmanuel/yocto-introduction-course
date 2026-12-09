# notes.md — U-Boot built from source for Raspberry Pi 3 Model B+ (tag hw02-uboot)

## Summary
- Board: **Raspberry Pi 3 Model B+** (BCM2837B0, 4x Cortex-A53, ARMv8-A, 64-bit).
- U-Boot: upstream release **v2026.07** (commit `ece349ad`), shallow clone from
  `https://source.denx.de/u-boot/u-boot.git`.
- Defconfig: **`rpi_arm64_defconfig`** (64-bit), out-of-tree build in `build/`.
- Toolchain: Ubuntu 26.04 `aarch64-linux-gnu-gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0`,
  `GNU ld (GNU Binutils for Ubuntu) 2.46`.
- Raspberry Pi firmware: `https://github.com/raspberrypi/firmware`, branch `master`,
  commit `56306e81b6701ad72f2fb2a1ff1b543c1d4de332` (8 Dec 2026), `boot/` folder only.
- Result: U-Boot boots to the `U-Boot>` prompt in QEMU's emulated Raspberry Pi 3
  (`uboot-serial-qemu.log`), reading the boot files from a virtual SD card with the same
  layout as the real one. Boot on the physical Pi 3 B+ over the serial console: see the last section.

## Files in this folder
| File | What it is |
|---|---|
| `u-boot.bin` | the U-Boot binary I built (loaded by the Pi firmware as the "kernel") |
| `bcm2837-rpi-3-b-plus.dtb` | the Pi 3 B+ device tree built by U-Boot (Task 1.6) |
| `config.txt` | the firmware configuration for the SD card |
| `uboot.config` | copy of `build/.config`, the exact configuration that was built |
| `build-uboot.log` | full log of `make O=build -j$(nproc)`, ends with `Build exit status: 0` |
| `qemu-boot.sh` | script that builds a virtual SD card and boots U-Boot in QEMU |
| `uboot-serial-qemu.log` | U-Boot console output from that QEMU boot |

Not committed (not my work, closed-source licence, or large): `bootcode.bin`, `start.elf`,
`fixup.dat`, `bcm2710-rpi-3-b-plus.dtb`, `overlays/disable-bt.dtbo` from the firmware commit above,
and the U-Boot source tree.

## Commands used
    # Part 1 - build
    git clone --depth=1 --branch v2026.07 https://source.denx.de/u-boot/u-boot.git
    cd u-boot
    export CROSS_COMPILE=aarch64-linux-gnu-
    export ARCH=arm64
    make O=build rpi_arm64_defconfig
    make O=build -j$(nproc) 2>&1 | tee build-uboot.log
    # outputs: build/u-boot.bin, build/arch/arm/dts/bcm2837-rpi-3-b-plus.dtb

    # Part 2 - firmware (only the boot/ folder, via sparse checkout)
    git clone --depth=1 --filter=blob:none --sparse https://github.com/raspberrypi/firmware.git
    cd firmware && git sparse-checkout set boot

    # SD-card staging folder ~/iomico/rpi3-boot/
    cp u-boot/build/u-boot.bin u-boot/build/arch/arm/dts/bcm2837-rpi-3-b-plus.dtb rpi3-boot/
    cp firmware/boot/{bootcode.bin,start.elf,fixup.dat,bcm2710-rpi-3-b-plus.dtb} rpi3-boot/
    mkdir rpi3-boot/overlays && cp firmware/boot/overlays/disable-bt.dtbo rpi3-boot/overlays/

    # SD card (real hardware), where /dev/sdX is the card:
    sudo parted /dev/sdX --script mklabel msdos mkpart primary fat32 1MiB 100%
    sudo mkfs.vfat -F 32 -n BOOT /dev/sdX1
    sudo mount /dev/sdX1 /mnt/boot && sudo cp -r rpi3-boot/. /mnt/boot/ && sync && sudo umount /mnt/boot

The build ran in a clean shell (`python3` = `/usr/bin/python3`), because my `~/.bashrc` used to
activate ESP-IDF's Python, which lacks `pyelftools` for U-Boot's build tools.

## SD-card contents (FAT32, MS-DOS partition table)
| File | Source | Why it is needed |
|---|---|---|
| `bootcode.bin` | RPi firmware | 2nd-stage GPU bootloader; the Pi 3 has no EEPROM, so it must be on the card |
| `start.elf` + `fixup.dat` | RPi firmware | GPU firmware for VideoCore IV (reads `config.txt`, loads DTB and "kernel") |
| `bcm2710-rpi-3-b-plus.dtb` | RPi firmware | the device tree the firmware looks for on a Pi 3 B+ and passes to U-Boot |
| `overlays/disable-bt.dtbo` | RPi firmware | moves the PL011 UART from Bluetooth to GPIO14/15 |
| `u-boot.bin` | built by me | the bootloader, loaded via `kernel=u-boot.bin` |
| `bcm2837-rpi-3-b-plus.dtb` | built by me | U-Boot's (upstream) device tree, collected as Task 1.6 asks |
| `config.txt` | written by me | `enable_uart=1`, `arm_64bit=1`, `kernel=u-boot.bin`, `dtoverlay=disable-bt` |

## Answers to the assignment questions

**Task 1.1 — full clone versus shallow single-branch clone.**
A full clone downloads the whole history (over 25 years of commits): big and slow, but it allows
`git log`, `git blame`, `git bisect`, switching versions offline and preparing patches. A shallow,
single-branch clone (`--depth=1 --branch v2026.07`) downloads only one snapshot (here 60 MB of git
data and one commit): fast and small, but with no history. To build one known release a shallow clone
is enough; to develop or debug U-Boot itself you need the full history (`git fetch --unshallow` converts).
I used v2026.07 instead of v2024.10 because Ubuntu 26.04 ships GCC 15, which is newer than v2024.10;
v2026.07 built with no warnings or errors.

**Task 1.2 — architecture and defconfig.**
The Pi 3 B+ is **64-bit** (ARMv8-A Cortex-A53; it can also run 32-bit). From
`doc/board/broadcom/raspberrypi.rst`: 64-bit defconfigs for the 3 B+ are `rpi_3_b_plus_defconfig`
and `rpi_arm64_defconfig`. I used `rpi_arm64_defconfig`: it "uses the device-tree provided by the
firmware instead of the embedded one", so one binary supports Pi 3/3+/4. `build/.config` confirms
`CONFIG_ARM64=y` and `CONFIG_OF_BOARD=y`. Its built-in default tree is `bcm2711-rpi-4-b`, but with
`OF_BOARD` the board's own tree is used; the boot log shows `devicetree: board`.

**Task 1.3 — which toolchain.** A 64-bit U-Boot needs the **ARM64 (AArch64)** cross-toolchain,
`aarch64-linux-gnu-`. A 32-bit build (`rpi_3_32b_defconfig`) would need `arm-linux-gnueabihf-`.

**Task 1.6 — DTB naming pattern.** `<SoC>-rpi-<model number>-<variant>.dtb`. Pi 4 B:
`bcm2711-rpi-4-b.dtb`; **Pi 2 Model B: `bcm2836-rpi-2-b.dtb`**; my Pi 3 B+: `bcm2837-rpi-3-b-plus.dtb`.
The Raspberry Pi firmware uses its own (downstream) names for the Pi 3, `bcm2710-rpi-3-b(-plus).dtb`;
that is the file it loads, so it is on the card as well.

**Task 2.2 — what the Pi 4 needs and skips; why `start*.elf` names differ.**
The Pi 4 **skips `bootcode.bin`**: its second-stage bootloader is in an on-board SPI EEPROM. The Pi 3 has
no EEPROM, so its boot ROM loads `bootcode.bin` from the SD card. Both need a GPU firmware pair, but a
different one: the Pi 4's BCM2711 has a VideoCore VI GPU (`start4.elf`/`fixup4.dat`), the Pi 3's BCM2837
has a VideoCore IV (`start.elf`/`fixup.dat`). The `fixup` file must match its `start` file. Both need
`disable-bt.dtbo` so U-Boot and Linux share one UART console.

**Why the firmware files are needed at all.** On a Raspberry Pi the VideoCore GPU boots first and runs
closed Broadcom firmware (`bootcode.bin`, `start.elf`) before the ARM cores start. U-Boot runs on the ARM
cores, so it cannot replace these stages; the firmware reads `config.txt` and loads U-Boot as if it were
the Linux kernel.

## Testing in QEMU (the instructor allowed QEMU when hardware is not at hand)
`qemu-boot.sh` creates a 64 MiB image with the same layout as the real card (MS-DOS label, one FAT32
partition from 1 MiB, the `rpi3-boot` files) and runs
`qemu-system-aarch64 -M raspi3b -kernel u-boot.bin -dtb bcm2837-rpi-3-b.dtb -drive if=sd,...`.
Observed in `uboot-serial-qemu.log`:
- `U-Boot 2026.07`, `RPI 3 Model B (0xa02082)`, `devicetree: board`, then the `U-Boot>` prompt;
- `mmc info` sees the SD card; `fatls mmc 0:1` lists every boot file, including `overlays/disable-bt.dtbo`;
- `fdt print / model` gives `"Raspberry Pi 3 Model B"`;
- `saveenv` writes `uboot.env` to the FAT partition (it was missing on first boot, hence
  `Unable to read "uboot.env"`);
- autoboot runs `bootcmd=bootflow scan`, finds no operating system yet (`Boot failed`), and stops at
  the prompt, as expected at this stage of the course.

Limitations of QEMU, and why they are fine here: QEMU emulates a Pi 3 **B** (not B+) and does not run
the GPU firmware, so it does not read `config.txt` or apply overlays. It loads `u-boot.bin` itself and
hands over the device tree, which is `start.elf`'s job on real hardware. That is also why the console
was on the mini UART (QEMU's second serial port) rather than the PL011 that `disable-bt` selects on the
real board. The `Card did not respond to voltage select` lines come from probing QEMU's second, empty
SD controller.

## Problems I ran into and how I solved them
- U-Boot's build needs `pyelftools`, but `python3` pointed to ESP-IDF's virtual environment (activated
  in `~/.bashrc`). I commented out that line (ESP-IDF is still available via the `get_idf` alias) and
  built in a fresh shell, where `python3` is `/usr/bin/python3`.
- Missing build dependencies (`libgnutls28-dev`, `swig`, `python3-pyelftools`) installed with `apt`.
- In QEMU, nothing appeared on the first serial port: without the overlay, the Pi 3's console is the
  mini UART, which is QEMU's second serial port (`-serial null -serial stdio`).

## Real hardware (Raspberry Pi 3 B+)
Pending: the board is not with me yet. The SD-card folder `rpi3-boot/` is ready; the plan is to
flash it as above, connect a 3.3 V USB-to-serial adapter (GND to pin 6, adapter RX to pin 8/GPIO14,
adapter TX to pin 10/GPIO15), run `picocom -b 115200 /dev/ttyUSB0 --logfile uboot-serial.log`, power
on, and add `uboot-serial.log` to this folder.
