// SPDX-License-Identifier: GPL-2.0
/*
 * crashme: a module whose only job is to crash the kernel when it loads.
 *
 *   NEVER put this in the boot configuration. Load it by hand only:
 *       insmod ./crashme.ko
 *
 * The bug: a store through a pointer that points at nothing (address 0).
 * A plain "*p = 42;" with p == NULL is undefined behaviour, so the compiler
 * may delete it or replace it with a trap instruction. WRITE_ONCE() makes the
 * access volatile: the compiler must emit a real store to that address, and
 * the CPU's MMU is what catches it (no page is mapped at address 0).
 */
#include <linux/init.h>
#include <linux/module.h>
#include <linux/kernel.h>

static int __init crash_init(void)
{
	int *p = NULL;

	pr_info("crashme: about to write through a NULL pointer...\n");
	WRITE_ONCE(*p, 42);                       /* boom */
	pr_info("crashme: you will never see this line\n");
	return 0;
}

static void __exit crash_exit(void)
{
	pr_info("crashme: unloaded (only possible if it never crashed)\n");
}

module_init(crash_init);
module_exit(crash_exit);

MODULE_LICENSE("GPL");
MODULE_AUTHOR("Emmanuel Sanusi");
MODULE_DESCRIPTION("Deliberately dereferences NULL in init: for reading oops/panic dumps");
