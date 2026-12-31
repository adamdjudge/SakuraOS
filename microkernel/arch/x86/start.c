/**
 * The SakuraOS Kernel
 * Copyright 2026 Adam Judge
 */

#include "../../kernel.h"

extern char cpuid_vendor[];
extern char cpuid_brand[];
extern unsigned short cpuid_base_freq;

extern void gdt_init();
extern void tss_init();
extern void uart_init(unsigned int baudrate);

void start(unsigned int multiboot_magic, unsigned int multiboot_info)
{
    gdt_init();
    tss_init();

    uart_init(9600);
    debug("Starting SakuraOS kernel...");
    debug("Compiled %s %s", __DATE__, __TIME__);
    debug("Processor: %s %s @ %d MHz", cpuid_vendor, cpuid_brand,
          cpuid_base_freq);
    debug("Multiboot magic: 0x%x", multiboot_magic);
    debug("Multiboot info: 0x%x", multiboot_info);
}
