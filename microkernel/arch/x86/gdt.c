/**
 * The SakuraOS Kernel
 * Copyright 2026 Adam Judge
 */

#include <stdint.h>

/* Maximum size for a segment descriptor. When page granularity is used, this
 * size represents the entire address space. */
#define MAX_SEGMENT_SIZE 0x100000

/* Settings for the `access` field of a segment descriptor */
#define ACCESS_P   0x80  /* Present */
#define ACCESS_K   0x00  /* Kernel segment */
#define ACCESS_U   0x60  /* User segment */
#define ACCESS_S   0x10  /* System: 0 = system segment (TSS), 1 = regular */
#define ACCESS_E   0x08  /* Executable */
#define ACCESS_RW  0x02  /* Readable/writable */
#define ACCESS_A   0x01  /* Accessed */
#define ACCESS_TSS 0x09  /* TSS, if S = 0 */

/* Settings for the `flags` field of a segment descriptor */
#define FLAG_G  0x8  /* Granularity: 0 = byte, 1 = page */
#define FLAG_DB 0x4  /* Mode: 0 = 16-bit, 1 = 32-bit */

/* Segment descriptor entry of the GDT */
struct __attribute__((aligned(8))) gdt_entry {
    uint16_t limit_lo;
    uint16_t base_lo;
    uint8_t base_mid;
    uint8_t access;
    uint8_t limit_hi_flags;
    uint8_t base_hi;
};

/* The Global Descriptor Table */
static struct {
    struct gdt_entry null_segment;
    struct gdt_entry kernel_code;
    struct gdt_entry kernel_data;
    struct gdt_entry user_code;
    struct gdt_entry user_data;
    struct gdt_entry tss;
} gdt;

/* Pointer structure for loading the GDT */
static struct __attribute__((packed)) {
    uint16_t size;
    uint32_t offset;
} gdt_ptr;

static void set_gdt_entry(struct gdt_entry *entry, uint32_t base, uint32_t size,
                          uint8_t access, uint8_t flags)
{
    uint32_t limit = size - 1;

    entry->limit_lo = limit;
    entry->base_lo = base;
    entry->base_mid = base >> 16;
    entry->access = access | ACCESS_P;
    entry->limit_hi_flags = ((limit >> 16) & 0xf) | (flags << 4);
    entry->base_hi = base >> 24;
}

void gdt_set_tss(uint32_t base, uint32_t size)
{
    set_gdt_entry(&gdt.tss, base, size, ACCESS_K | ACCESS_TSS, FLAG_DB);
}

/* Initialize and load the GDT, then set segment registers appropriately. */
void gdt_init()
{
    set_gdt_entry(&gdt.kernel_code, 0, MAX_SEGMENT_SIZE,
                  ACCESS_K | ACCESS_S | ACCESS_E | ACCESS_RW, FLAG_G | FLAG_DB);
    set_gdt_entry(&gdt.kernel_data, 0, MAX_SEGMENT_SIZE,
                  ACCESS_K | ACCESS_S | ACCESS_RW, FLAG_G | FLAG_DB);
    set_gdt_entry(&gdt.user_code, 0, MAX_SEGMENT_SIZE,
                  ACCESS_U | ACCESS_S | ACCESS_E | ACCESS_RW, FLAG_G | FLAG_DB);
    set_gdt_entry(&gdt.user_data, 0, MAX_SEGMENT_SIZE,
                  ACCESS_U | ACCESS_S | ACCESS_RW, FLAG_G | FLAG_DB);

    gdt_ptr.offset = (uint32_t)&gdt;
    gdt_ptr.size = sizeof(gdt) - 1;

    __asm__ __volatile__(
        "lgdt gdt_ptr;"
        "jmpl $0x8, $1f;"
        "1: movw $0x10, %%ax;"
        "movw %%ax, %%ds;"
        "movw %%ax, %%ss;"
        "movw %%ax, %%es;"
        "movw %%ax, %%fs;"
        "movw %%ax, %%gs;"
        ::: "eax"
    );
}
