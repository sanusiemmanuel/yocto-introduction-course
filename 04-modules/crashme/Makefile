# Out-of-tree build of crashme.ko against your kernel tree.
# -g keeps DWARF debug info in the .ko, so scripts/faddr2line and
# scripts/decode_stacktrace.sh can turn "crash_init+0x18/0x40" into file:line.
ifneq ($(KERNELRELEASE),)
obj-m := crashme.o
ccflags-y += -g
else
KDIR          ?= $(HOME)/iomico/linux/build
ARCH          ?= arm64
CROSS_COMPILE ?= aarch64-linux-gnu-
KMAKE = $(MAKE) -C $(KDIR) M=$(CURDIR) ARCH=$(ARCH) CROSS_COMPILE=$(CROSS_COMPILE) LOCALVERSION=
all:
	$(KMAKE) modules
clean:
	$(KMAKE) clean
.PHONY: all clean
endif
