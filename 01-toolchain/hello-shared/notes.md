# notes.md — hello-shared (tag hw01-toolchain)

## Toolchain
- Host: Ubuntu 26.04 LTS on an x86_64 laptop.
- Cross-compiler: the Ubuntu packages `gcc-aarch64-linux-gnu` and `binutils-aarch64-linux-gnu`,
  version `aarch64-linux-gnu-gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0`.
- Prefix `aarch64-linux-gnu-`. The Makefile builds every tool name as `$(CROSS_COMPILE)gcc`,
  so `export CROSS_COMPILE=aarch64-linux-gnu-` selects the ARM64 compiler. The Ubuntu tools
  are in `/usr/bin`, so no `PATH` change is needed.

## Build command
Run from the `hello-shared` folder:

    export CROSS_COMPILE=aarch64-linux-gnu-
    make clean && make

The complete log of a clean build is in `build.log` (it ends with `Build exit status: 0`).

## How the build works
- `message.c` is compiled with `-fPIC` into `message.o`, then linked with `-shared` into the
  shared library `libmessage.so` (its soname is `libmessage.so`).
- `main.c` is compiled into `main.o` and linked with `-L. -lmessage`. This links against the
  library *by name*: `print_message` is not copied into `hello`; `hello` only records that it
  needs `libmessage.so`.
- `-Wl,-rpath,'$ORIGIN'` stores a run-time search path in `hello` so the library can be found
  on the target.
- Each object lists its source file and `message.h` as prerequisites, so changing the header
  recompiles both objects. `make clean` removes `hello`, `libmessage.so` and the `.o` files.

## Answers to the assignment questions

**1. Which option produces position-independent code, and why is it used for shared libraries?**
`-fPIC`. A shared library is loaded at a different memory address in every program that uses it.
PIC code does not depend on a fixed address: it uses addresses relative to itself, and reaches
outside functions through small tables (GOT/PLT) that the loader fills in. So the library's code
never has to be changed when it is loaded, and one copy in memory can be shared by all programs.
Without `-fPIC` the linker refuses to build the shared library on AArch64.

**2. Why does compiling successfully on my PC not mean the program can run on my PC?**
The cross-compiler runs on my x86_64 laptop but produces ARM64 (AArch64) machine code, which my
laptop's processor cannot execute. When I ran `./hello` on the laptop, the kernel read the ELF
header, saw the wrong machine type and refused:
`cannot execute binary file: Exec format error`. The program also needs the target's dynamic
loader and ARM64 C library, which my laptop does not use. Compiling only proves the code is valid
for the target.

**3. Which NEEDED entry in `hello` records the dependency on my library?**
From `readelf -d hello` (see `verify.log`):

     0x0000000000000001 (NEEDED)             Shared library: [libmessage.so]

**4. Where is `print_message` undefined, and where is it defined?**
Undefined (`UND`) in `hello`, defined in `libmessage.so` (section 11, `.text`, with a real address):

    hello:          6: 0000000000000000     0 FUNC    GLOBAL DEFAULT  UND print_message
    libmessage.so:  8: 0000000000000620    12 FUNC    GLOBAL DEFAULT   11 print_message

**5. Which library supplies the C output routine used by `message.c`?**
GCC turned my `printf("...\n")` into the simpler `puts`. It is undefined in `libmessage.so` and
comes from the GNU C library, `libc.so.6` (the library lists `NEEDED libc.so.6`):

     6: 0000000000000000     0 FUNC    GLOBAL DEFAULT  UND puts@GLIBC_2.17 (2)

**6. How will the dynamic loader find `libmessage.so` on another machine?**
`hello` contains `(RUNPATH) Library runpath: [$ORIGIN]`. When `hello` starts, the loader
`/lib/ld-linux-aarch64.so.1` replaces `$ORIGIN` with the folder that contains `hello` and looks
for `libmessage.so` there. So it works whenever both files are copied into the same folder.

## Runtime-loader choice and why
I chose an `$ORIGIN` run path rather than `LD_LIBRARY_PATH`. It is built into the program, so it
works for any user and any folder without setting anything first, and no absolute path from my
laptop is stored. `LD_LIBRARY_PATH=. ./hello` would also work, but it has to be typed every time.
Note: `-L.` is only used by the linker on my laptop at build time and is not stored in `hello`;
finding the library at run time is the separate job of `$ORIGIN`.

## Problems I ran into and how I solved them
- The cross-compiler was not installed at first. I installed `gcc-aarch64-linux-gnu` and
  `binutils-aarch64-linux-gnu` with `apt`. The first attempt failed because the sudo password
  prompt timed out, so I ran the install again.
- Running `./hello` on my laptop gives `Exec format error`. This is expected and confirms the
  binary is ARM64, not x86_64.
- To submit with git, installing the GitHub CLI failed with `500 Internal Server Error` from
  Ubuntu's ESM server. I installed the version from the normal Ubuntu archive instead with
  `sudo apt install gh=2.46.0-4`.

## Optional: run on ARM64 hardware
Not done yet. My target is a Raspberry Pi 3 Model B+; running the program needs a 64-bit
Raspberry Pi OS on it, because `hello` is an AArch64 binary.
