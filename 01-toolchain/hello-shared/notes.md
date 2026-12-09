# notes.md — hello-shared

## Toolchain
- Host: Ubuntu 26.04 LTS, x86_64
- Cross toolchain: Ubuntu package `gcc-aarch64-linux-gnu` (GCC 15.x, glibc sysroot),
  prefix `aarch64-linux-gnu-`, selected with `export CROSS_COMPILE=aarch64-linux-gnu-`.
  (Bootlin alternative: `export PATH=<toolchain>/bin:$PATH` and `CROSS_COMPILE=aarch64-linux-`.)

## Build command
    export CROSS_COMPILE=aarch64-linux-gnu-
    make clean && make

Outputs: `hello` (ARM aarch64 ELF executable) and `libmessage.so` (ARM aarch64 ELF shared object).

## How the build is structured
- `message.c` is compiled with `-fPIC` and linked with `-shared` into `libmessage.so`
  (soname `libmessage.so`).
- `main.c` is compiled normally and linked with `-L. -lmessage`, so `print_message`
  stays an *undefined* symbol in `hello` and is resolved at run time from the library.
- Header dependencies are listed explicitly, so editing `message.h` rebuilds both objects.

## Runtime-loader choice: `$ORIGIN` RUNPATH
`hello` is linked with `-Wl,-rpath,'$ORIGIN'`. `readelf -d hello` shows
`(RUNPATH) Library runpath: [$ORIGIN]`. At run time the dynamic loader
(`/lib/ld-linux-aarch64.so.1`) replaces `$ORIGIN` with the directory that contains
the executable, so `hello` finds `libmessage.so` whenever both files sit in the same
directory, wherever that directory is. No absolute host path is baked in, and the
user does not need to set `LD_LIBRARY_PATH`.

Why not `LD_LIBRARY_PATH`? It also works (`LD_LIBRARY_PATH=. ./hello`) but must be set
in every shell that starts the program. It is fine for testing and wrong for a product.

`-L.` (link time) and `$ORIGIN` (run time) are two separate steps: `-L.` only helps
the linker on the host find the library; it is *not* recorded in the binary.

## Problems solved
- `./hello` on the x86_64 host fails with "Exec format error". This is expected,
  because the binary contains AArch64 machine code.
- Raspberry Pi 3 needs a **64-bit** userspace (Raspberry Pi OS Lite 64-bit) to run an
  AArch64 binary; verified with `dpkg --print-architecture` -> `arm64`.
- (add anything else you ran into here)
