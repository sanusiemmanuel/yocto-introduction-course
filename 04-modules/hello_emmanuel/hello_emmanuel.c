// SPDX-License-Identifier: GPL-2.0
/*
 * hello_emmanuel: the smallest useful out-of-tree kernel module.
 * It greets someone by name when it is loaded and says goodbye when it is
 * removed. The name is a load-time parameter, not compiled in:
 *
 *   insmod  ./hello_emmanuel.ko name=Emmanuel      (by path)
 *   modprobe  hello_emmanuel   name=Emmanuel       (by name, after install + depmod)
 *   cat /sys/module/hello_emmanuel/parameters/name (read it back)
 */
#include <linux/init.h>      /* __init, __exit                         */
#include <linux/module.h>    /* module_init/exit, MODULE_*, module_param */
#include <linux/kernel.h>    /* pr_info                                 */
#include <linux/utsname.h>   /* init_utsname(): the running kernel release */

/* charp = "char pointer": the kernel parses the string and points us at it. */
static char *name = "world";
/* 0444 = readable by everyone, writable by no one:
 * creates /sys/module/hello_emmanuel/parameters/name (read-only). */
module_param(name, charp, 0444);
MODULE_PARM_DESC(name, "Who to greet (default: world)");

/* Runs once, when the module is loaded. 0 = stay loaded; <0 = abort the load. */
static int __init hello_init(void)
{
	pr_info("hello_emmanuel: Hello, %s! (loaded into %s)\n",
		name, init_utsname()->release);
	return 0;
}

/* Runs once, when the module is removed (rmmod / modprobe -r). */
static void __exit hello_exit(void)
{
	pr_info("hello_emmanuel: Goodbye, %s!\n", name);
}

module_init(hello_init);
module_exit(hello_exit);

MODULE_LICENSE("GPL");       /* not optional: without it the kernel is tainted */
MODULE_AUTHOR("Emmanuel Sanusi");
MODULE_DESCRIPTION("Hello-world module for the IOMICO kernel-modules homework");
MODULE_VERSION("1.0");
