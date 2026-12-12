#include <linux/init.h>    // Required for __init and __exit macros
#include <linux/module.h>  // Required for all kernel modules
#include <linux/printk.h>  // Required for pr_info()

MODULE_LICENSE("GPL");
MODULE_AUTHOR("Your Name");
MODULE_DESCRIPTION("A minimal Hello World Linux kernel module");

static int __init hello_init(void)
{
    pr_info("Hello, world! Kernel module loaded.\n");
    return 0; // A non-zero return means loading failed
}

static void __exit hello_exit(void)
{
    pr_info("Goodbye, world! Kernel module unloaded.\n");
}

module_init(hello_init);
module_exit(hello_exit);

