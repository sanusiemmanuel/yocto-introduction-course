# notes.md — Kernel modules (tag hw04-modules)

## Summary
- **Route: QEMU.** My board is a Raspberry Pi **3 B+** and it is not with me, so everything ran under
  `qemu-system-aarch64 -M virt` with the arm64 kernel from the kernel homework (`6.18.67-v8-emmanuel-sanusi`,
  `bcm2711_defconfig`, tag `hw03-kernel`) and a BusyBox initramfs as the whole root filesystem.
- **My module:** `hello_emmanuel`, parameter `name` (charp, sysfs mode 0444), value **`Emmanuel`**.
  Built out of tree against `~/iomico/linux/build` (my kernel tree, not Ubuntu's headers), cross-compiled for arm64.
- **vermagic:** `6.18.67-v8-emmanuel-sanusi SMP preempt mod_unload modversions aarch64`, identical to `uname -r`
  on the target, marker included.
- **sha256(hello_emmanuel.ko)** = `46f3988eebad210fa81d0f62b894f71814d852176f0bcfcae11934bf3181ed5d`
- **Boot-time load:** works. After a reboot with nothing typed, `dmesg` shows `hello_emmanuel: Hello, Emmanuel!`.
- **crashme:** NULL-pointer store in `module_init`. Plain run gives an **oops** (insmod segfaults, kernel lives on);
  with `oops=panic` on the command line it gives a real **panic** (`Kernel panic - not syncing: Oops: Fatal exception`).
- **Checkpoints 1–2:** the prebuilt `.ko` was **not available to me**: the assignment page's `provided/` link is a
  relative link that 404s on Thinkific, and there is no attachment on the lesson or in the course repo
  (`iomico/yocto-introduction-course` only has `l1`–`l3` homework branches). I did the checkpoints with three
  **stand-ins** that I built myself to reproduce the realistic cases, and wrote `checkpoint1-2/inspect-ko.sh` to
  repeat checkpoint 1 on your module the moment I get it. I will add that result here.

## Deliverables
| # | What | File(s) |
|---|---|---|
| 1 | `.c` source and Makefile | `hello_emmanuel/hello_emmanuel.c`, `hello_emmanuel/Makefile` |
| 2 | built `.ko` + sha256 | `hello_emmanuel/hello_emmanuel.ko`, `hello_emmanuel.ko.sha256` |
| 3 | `modinfo` of my `.ko` | `hello_emmanuel/modinfo.txt` |
| 4 | boot log, module loading by itself, greeting me | `logs/boot-autoload.log` (lines `init: modprobe …` and `Hello, Emmanuel!`) |
| 5 | `lsmod` line + `cat …/parameters/name` | `logs/lsmod-and-param.txt` |
| 6 | checkpoints 1–2 | this file + `checkpoint1-2/`, `logs/load-standins*.log` |
| 7 | `crashme.c` + full traces | `crashme/crashme.c`, `logs/crash-oops.log` (plain fault), `logs/crash-panic.log` (real panic), `logs/crash-oops-twice.log` (D taint), `logs/decode-trace.txt` |
| 8 | notes | this file |
| – | how to reproduce | `boot/` (`/init`, `/etc/modules`, `make-initramfs.sh`, `qemu-boot.sh`, the typed command lists), `hello_emmanuel/build.log`, `install.log` |

## Checkpoint 1 — inspect a module you were handed
- **License, description, author, parameters:** `modinfo file.ko` prints `license:`, `description:`, `author:`
  and one `parm:` line per parameter (`name:description (type)`).
- **Which kernel it was built for:** the **`vermagic:`** field (kernel release + `SMP preempt mod_unload modversions` + arch).
- **Does it match my board, in one command:** `modinfo -F vermagic x.ko; uname -r` on the board (compare the first word).
  Without a board: `cat ~/iomico/linux/build/include/config/kernel.release`.
- **Where the text lives:** it is not a separate file; it is an ELF **section called `.modinfo`** inside the `.ko`, a list
  of `key=value` strings separated by NUL bytes, put there by the `MODULE_LICENSE()`/`MODULE_AUTHOR()`/`module_param()`
  macros (and `vermagic=` added by modpost from the tree you built against). `modinfo` just opens the ELF file and
  prints that section:
  ```
  aarch64-linux-gnu-objcopy -O binary --only-section=.modinfo x.ko /dev/stdout | tr '\0' '\n'
  version=1.0 … license=GPL … parm=name:Who to greet (default: world) … vermagic=6.18.67-v8 SMP preempt mod_unload modversions aarch64
  ```
  Next to it is `__versions`: the CRC of every kernel symbol the module uses (`_printk`, `param_ops_charp`, `module_layout`…).

## Checkpoint 2 — try to load it (stand-ins; output in `logs/load-standins*.log`)
| Module | Built against | What happened | Loader says | Kernel says (dmesg) |
|---|---|---|---|---|
| `mismatched-x86.ko` | Ubuntu host headers (`7.0.0-48-generic`, x86-64) | **refused** | `invalid module format` | `Invalid architecture in ELF header: 62` (62 = EM_X86_64) |
| `mismatched-v8.ko` | same source, same config, release `6.18.67-v8` (no marker), with modversions | **loaded** | – | `Hello, standin!` |
| `mismatched-v8-nomodversions.ko` | release `6.18.67-v8`, `CONFIG_MODVERSIONS` off | **refused** | `invalid module format` | **nothing at all** |
| `/bin/busybox` | not a module | refused | `invalid module format` | `Invalid ELF header type: 2 != 1` (EXEC, not REL) |
| `modprobe definitely_not_a_module` | – | refused | `module '…' not found` | nothing: modprobe never reached the kernel |

What I learned:
1. **insmod only gets an errno.** "Invalid module format" is `-ENOEXEC`, the same text for three different causes.
   The reason is in the kernel's ring buffer, so `dmesg` is the next command, always. Only the kernel's message is useful.
2. **First attempt said `File exists`,** not a format error: my own `hello_emmanuel` was already autoloaded and the
   stand-in has the same module name. The kernel checks the name before anything else. `rmmod` first.
3. **Why `mismatched-v8.ko` loaded although its vermagic is `6.18.67-v8` and my kernel is `…-v8-emmanuel-sanusi`.**
   I checked the source, `kernel/module/version.c`, `same_magic()`: when the module has symbol CRCs (modversions),
   the kernel **skips the release part** of vermagic and compares only the rest (`SMP preempt mod_unload modversions aarch64`).
   The real check is then the CRC of every symbol in `__versions` against the running kernel's. Same source, same
   config ⇒ same struct layouts ⇒ same CRCs ⇒ accepted. If one config option had changed a structure, I would get
   `disagrees about version of symbol …`. (`modprobe` would still not find it by name, because it is not in
   `/lib/modules/$(uname -r)/`.)
4. **The silent refusal.** A module with no `__versions` section in a kernel built with `CONFIG_MODVERSIONS=y` goes through
   `try_to_force_load()`, which returns `-ENOEXEC` **without printing** because `CONFIG_MODULE_FORCE_LOAD` is off. So
   "dmesg tells you why" has an exception: when dmesg is empty, compare `modinfo -F vermagic` (no `modversions` word)
   with the kernel.
5. **What I would change to make a refused module load:** rebuild it from source against the exact tree the board runs
   (`make -C <that kernel's build dir> M=$PWD ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-`). Never `modprobe --force`.

## Checkpoint 3 — write and build my own
- **The contract:** `module_init(fn)` (runs once at load; **its return value decides whether the module stays**: 0 = loaded,
  negative errno = load aborted, module freed) and `module_exit(fn)` (runs at `rmmod`).
- **No printf:** `pr_info()` → kernel ring buffer → `dmesg`.
- **The non-optional macro:** `MODULE_LICENSE("GPL")`. Without it: modpost warning, `module license 'unspecified' taints
  kernel`, and GPL-only symbols are refused.
- **Parameter:** `module_param(name, charp, 0444)` + `MODULE_PARM_DESC`; default `"world"`. 0444 creates
  `/sys/module/hello_emmanuel/parameters/name` (readable, not writable).
- **Build:** `make -C ~/iomico/linux/build M=$PWD ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- LOCALVERSION= modules`
  (which tree, which architecture, which toolchain). `file` says `ELF 64-bit LSB relocatable, ARM aarch64`.
- **Result:** `insmod /root/hello_emmanuel.ko name=Emmanuel` → `Hello, Emmanuel!`; `cat …/parameters/name` → `Emmanuel`;
  `rmmod` → `Goodbye, Emmanuel!` (`logs/boot-autoload.log`, end).

## Checkpoint 4 — load at boot, with my name
- **Install:** `make … INSTALL_MOD_PATH=$HOME/iomico/rootfs-staging modules_install` (the variable points at the target's
  root filesystem instead of my laptop's `/`). It went to `lib/modules/6.18.67-v8-emmanuel-sanusi/`**`updates/`**
  (the lecture slide says `extra/`; this kernel's default `INSTALL_MOD_DIR` is `updates`) and was xz-compressed
  because the kernel has `CONFIG_MODULE_COMPRESS_ALL=y`.
- **The command before `modprobe` can find it by name:** `depmod` (modules_install ran it for me: `DEPMOD` line),
  writing `modules.dep` (+ `modules.alias`, …). Without it: `modprobe: module not found`.
- **Config file:** `/etc/modprobe.d/hello_emmanuel.conf` with `options hello_emmanuel name=Emmanuel`, read by modprobe
  **when the module loads** (never by insmod, and never again for an already loaded module).
  **On my BusyBox rootfs it does nothing:** BusyBox is built with `CONFIG_MODPROBE_SMALL=y`, which ignores
  `/etc/modprobe.d/`. Proven: with the file in place, a plain `modprobe hello_emmanuel` greeted **`world`**.
  So I pass the parameter on the modprobe line, as the assignment says is correct for BusyBox.
- **Which init:** none of the usual ones. My initramfs's PID 1 is my own `/init` shell script (no systemd ⇒ no
  `/etc/modules-load.d/`; no BusyBox init ⇒ no `/etc/inittab`/`rcS`). So `/init` is where autoload goes: it reads
  `/etc/modules` (one module + its parameters per line) and runs `modprobe hello_emmanuel name=Emmanuel`.
  On Raspberry Pi OS (systemd) it would be `/etc/modules-load.d/hello.conf` + the modprobe.d file; in Yocto
  `KERNEL_MODULE_AUTOLOAD` + `KERNEL_MODULE_PROBECONF`.
- **The initramfs is the "SD card"**, so after every change `boot/make-initramfs.sh` rebuilds it.
- **Result** (`logs/boot-autoload.log`, nothing typed before):
  ```
  [    1.252475] Run /init as init process
  init: modprobe hello_emmanuel name=Emmanuel
  [    1.428376] hello_emmanuel: loading out-of-tree module taints kernel.
  [    1.434533] hello_emmanuel: Hello, Emmanuel! (loaded into 6.18.67-v8-emmanuel-sanusi)
  ~ # lsmod
  hello_emmanuel 12288 0 - Live 0xffffffd191662000 (O)
  ~ # cat /sys/module/hello_emmanuel/parameters/name
  Emmanuel
  ```
  `Used by` = 0 (nobody holds it), `initstate` = `live`, `/proc/sys/kernel/tainted` = 4096 = bit 12 = `O` (out-of-tree).

## Checkpoint 5 — break it on purpose
`crashme.c` does `WRITE_ONCE(*p, 42)` with `p = NULL`. A plain `*p = 42` is undefined behaviour and the compiler may
delete it; `WRITE_ONCE` is a volatile access, so a real store is emitted. Checked in the disassembly:
`mov x0, #0x0; mov w1, #0x2a; str w1, [x0]`. It is **not** in `/etc/modules`, only loaded by hand.

**Plain run (`logs/crash-oops.log`):** insmod prints `Segmentation fault` (exit status 139). The board **keeps going**:
`uname -r` and `lsmod` still answer. That is what the lecture predicted (an *oops*: the kernel kills the task that
was running, `insmod`, and carries on), but I had expected a dead board. `lsmod` shows `crashme … Loading (O+)`
forever, `rmmod crashme` → `Device or resource busy`, and a second `insmod crashme.ko` **hung forever** (it waits for
the first load to finish). That is why you reboot after an oops.

**Reading the dump:**
- `Unable to handle kernel NULL pointer dereference at virtual address 0000000000000000`: what happened.
  `ESR … DABT (current EL)`, `WnR = 1`: a data abort, at kernel level, on a **write**.
- `Internal error: Oops: … [#1] SMP`: oops number 1 since boot.
- `Modules linked in: crashme(O+) hello_emmanuel(O)`: `O` = out-of-tree, **`+` = being loaded right now**.
- `CPU: 3 … PID: 85 Comm: insmod`: the process that was running: insmod.
- **Where it died, one line:** `pc : crash_init+0x28/0xfd0 [crashme]`: program counter in my function, 0x28 bytes in.
  (`lr : crash_init+0x20` is the return address of the `pr_info` call just before.)
- **How it got there:** the `Call trace:` block, **read from the top: innermost first**:
  `crash_init` ← `do_one_initcall` ← `do_init_module` ← `load_module` ← `__do_sys_init_module` ← `el0_svc` (the system
  call from user space). `do_one_initcall`/`do_init_module`/`load_module` are the lines that **prove it died during
  module loading**.
- `Code: … (b9000001)`: the bytes around the PC; the one in brackets is the faulting instruction, `str w1, [x0]`.
- **Tainted:** before: `G O` (4096). After the oops the kernel adds **`D` = DIE** (bit 7): `/proc/sys/kernel/tainted`
  = 4224 = 4096 + 128. The first dump still shows `G O` because `D` is set *after* it is printed; the next one
  (`logs/crash-oops-twice.log`, `[#2]`) shows `Tainted: G D O … [D]=DIE, [O]=OOT_MODULE`. The kernel is saying "I have
  oopsed; from now on my own state may be corrupted, don't trust me, and anyone reading a later bug report should
  know that". That is why, when reporting a bug, only the **first** oops of a boot is trusted.
- **Offset → source line** (`logs/decode-trace.txt`): `scripts/faddr2line crashme.ko crash_init+0x28` →
  `crash_init at crashme.c:23`, the `WRITE_ONCE` line. (I built crashme with `-g`; my kernel has no debug info.)
  Gotcha: with the size part `+0x28/0xfd0` it refuses (`size mismatch (0xfd0 != 0x48)`): the running kernel guessed
  the size of an `__init` function up to the next symbol, the file says 0x48. Drop the `/size`.
  `scripts/decode_stacktrace.sh vmlinux <kernel build> <module dir> < trace` does the same for the whole trace.

**Real panic (`logs/crash-panic.log`):** the setting is `panic_on_oops`. Three ways to set it: Kconfig
`CONFIG_PANIC_ON_OOPS` (*Kernel hacking → Debug Oops, Lockups and Hangs → Panic on Oops*, the same `.config`/menuconfig
as the kernel homework; needs a rebuild), the boot parameter **`oops=panic`**, or at run time
`echo 1 > /proc/sys/kernel/panic_on_oops`. I used `oops=panic` so that my submitted hw03 `Image` stays byte-identical
(`/proc/sys/kernel/panic_on_oops` = 1 in the log). (Note: `panic_on_oops=1` on the command line, as on the slide, is not
a kernel parameter; `sysctl.kernel.panic_on_oops=1` would also work.) Same dump, then:
```
Kernel panic - not syncing: Oops: Fatal exception
SMP: stopping secondary CPUs
Kernel Offset: 0x1a2c200000 from 0xffffffc080000000
---[ end Kernel panic - not syncing: Oops: Fatal exception ]---
```
No shell, no Segmentation fault, nothing more answers: QEMU had to be killed (with `panic=N` it would reboot after N s).

**Should a shipped product panic on oops?**
- *Yes:* after an oops the kernel is in an unknown state (locks held, memory maybe corrupted). A device that keeps running
  half-broken can do damage or give wrong results silently. Panicking + `panic=5` (reboot) + a hardware watchdog gives a
  fast, clean recovery to a known state, and with pstore/ramoops/kdump you keep the dump for later.
- *No:* one bug in an unimportant driver (a sensor, Wi-Fi) now reboots the whole device; if the bug triggers at every boot
  you get a reboot loop or a brick in the field. During development you want the box alive to read logs and debug.

## What broke, and how I worked it out
1. **Makefile comments.** I first had `CROSS_COMPILE ?= aarch64-linux-gnu-    # which toolchain`: make keeps the spaces
   before `#` in the value, giving `aarch64-linux-gnu-    gcc`. Comments moved to their own lines.
2. **No provided `.ko`.** The link is broken on Thinkific (relative link from the course repo); stand-ins + script instead.
3. **`File exists`** loading a stand-in: same module name as my autoloaded module; `rmmod` first.
4. **The stand-in with a wrong release string loaded.** Not a mistake: read `same_magic()` in the kernel source (modversions).
5. **An empty dmesg** for the no-modversions stand-in: found `try_to_force_load()` returning `-ENOEXEC` silently.
6. **`/etc/modprobe.d` ignored** (greeted `world`): BusyBox `CONFIG_MODPROBE_SMALL=y`; parameter moved to the modprobe line.
7. **Second crashme load hung** (same name still "Loading"); a copy named `crashme2` (`crashme2/Kbuild`, same source) gave
   the second oops that shows the `D` taint.
8. **`faddr2line` "no match"** with the size suffix; works with just `function+offset`.

## Answers to the questions
**What I did to get a module built for my board, and what changes for another board.** I built against the exact,
configured and built kernel tree that the target runs (`~/iomico/linux/build`: it has `.config`, `Module.symvers`,
generated headers and `scripts/`), with `make -C $KDIR M=$PWD ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- modules`,
checked `file` (AArch64) and `modinfo -F vermagic` against `uname -r`, installed with `modules_install
INSTALL_MOD_PATH=<target rootfs>` so depmod indexed it, and put it in the target's root filesystem. For a different board:
the kernel tree/config that board runs (another defconfig or vendor tree), maybe another `ARCH`/`CROSS_COMPILE`
(e.g. `arm` + `arm-linux-gnueabihf-` for a 32-bit board), and its own rootfs/init system for autoloading. The module
source itself does not change.

**A .ko and a device, and it won't load: first, second, third.** (1) Read the kernel's reason: `dmesg | tail`
right after the failure (insmod's errno says almost nothing). (2) Inspect without loading: `file` (architecture),
`modinfo` (`vermagic` vs `uname -r`, `depends:`, license), `modinfo -F vermagic` lacking `modversions` if dmesg is
silent. (3) Check the environment: is it installed under `/lib/modules/$(uname -r)/` and was depmod run (for
`modprobe` "not found"), are its dependencies loaded, is a module with the same name already loaded, does the
hardware/device-tree node it binds to exist. Fix by rebuilding against the board's kernel, not by forcing.

**Why one exact kernel, when programs don't care.** A program talks to the kernel only through system calls, a stable
interface that the kernel promises never to break, so one binary runs on many kernels. A module has no such boundary:
it is linked straight into the running kernel and calls its internal functions and uses its internal structures
directly. Those change with every version and with config options (a field added under one `CONFIG_` shifts every
offset after it). Code compiled for another layout would read and write the wrong memory, so the kernel refuses unless
vermagic (and with modversions, every symbol's CRC) matches.

**Same bug in user space: segfault, machine shrugs; in my module: the kernel goes too. Why, and what it means for
review.** A user program runs at EL0 in its own virtual address space; the MMU traps the bad access and the kernel,
which is still healthy, kills just that process. A module runs at EL1 *inside* the kernel: there is no one above it
to clean up. The fault happens in the kernel itself, which can only kill the current task (and may leave locks held
and memory corrupted) or stop everything. For review this means: treat driver code as if every bug could crash or
corrupt the whole device. Check every pointer that can be NULL or come from user space (`copy_from_user`), every
error path in init (return a negative errno, undo what was done), buffer sizes, locking, and that nothing is used
after `module_exit`. Test with KASAN/lockdep-type debug options, and never trust "it worked once".
