/**
 * The SakuraOS Kernel
 * Copyright 2026 Adam Judge
 */

#include <stdint.h>
#include <stddef.h>

/* GDT kernel code segment selector */
#define SEG_KCODE 0x8
/* GDT TSS segment selector */
#define SEG_TSS 0x28

struct tss {
    uint32_t _pad0;
    uint32_t esp0;             /* ESP when escalating to privilege level 0 */
    uint16_t ss0;              /* SS when escalating to privilege level 0 */
    uint16_t _pad1[46];
    uint16_t iopb;             /* Offset of I/O permission bitmap */
    uint32_t _pad2;
    uint32_t io_bitmap[2048];  /* I/O permission bitmap */
};

/* The Task State Segment */
static struct tss tss;

extern void gdt_set_tss(uint32_t base, uint32_t size);

/* Initialize the TSS, configure its GDT segment descriptor, and load it. */
void tss_init()
{
    tss.ss0 = SEG_KCODE;
    tss.iopb = offsetof(struct tss, io_bitmap);

    for (int i = 0; i < 2048; i++)
        tss.io_bitmap[i] = 0xffffffff;
    
    gdt_set_tss((uint32_t)&tss, sizeof(tss));
    __asm__ __volatile__("ltr %%ax" :: "a" (SEG_TSS));
}

/* Set TSS.ESP0 to the kernel stack of the thread being switched to. */
void tss_set_esp0(uint32_t esp0)
{
    tss.esp0 = esp0;
}
