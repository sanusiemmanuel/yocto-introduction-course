# Out-of-tree build of hello_emmanuel.ko against YOUR kernel tree (not the distro's).
#
#   make                 build hello_emmanuel.ko
#   make install         install into $(INSTALL_MOD_PATH)/lib/modules/<release>/ (+ depmod)
#   make clean
#
# Kbuild reads this file twice: once from the command line (KERNELRELEASE
# empty -> the "else" part runs make inside the kernel tree), and once from
# inside the kernel's build (KERNELRELEASE set -> only obj-m matters).

ifneq ($(KERNELRELEASE),)
obj-m := hello_emmanuel.o
else

# The three things make must know when cross-compiling
# (comments on their own lines: a comment after a value leaves trailing spaces in it).
# Which tree: a configured AND built kernel tree (has .config, Module.symvers, scripts/).
KDIR          ?= $(HOME)/iomico/linux/build
# Which architecture.
ARCH          ?= arm64
# Which toolchain (prefix, note the trailing dash).
CROSS_COMPILE ?= aarch64-linux-gnu-
# The root filesystem on the "SD card" (here: the staging rootfs), not the host's /.
INSTALL_MOD_PATH ?= $(HOME)/iomico/rootfs-staging

KMAKE = $(MAKE) -C $(KDIR) M=$(CURDIR) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS_COMPILE) LOCALVERSION=

all:
	$(KMAKE) modules

install:
	$(KMAKE) INSTALL_MOD_PATH=$(INSTALL_MOD_PATH) modules_install

clean:
	$(KMAKE) clean

.PHONY: all install clean
endif
