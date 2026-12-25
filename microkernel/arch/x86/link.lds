OUTPUT_FORMAT(elf32-i386)
OUTPUT_ARCH(i386:i386)
ENTRY(_entry)

SECTIONS
{
    . = 0x100000;
    __kernel_base_phys = .;

    .entry :
    {
        *(.multiboot)
        *(.entry.text)
    }

    . += 0xC0000000;

    .text : AT (ADDR(.text) - 0xC0000000)
    {
        *(.text)
    }

    .rodata : AT (ADDR(.rodata) - 0xC0000000)
    {
        *(.rodata)
    }

    .data ALIGN(4K) : AT (ADDR(.data) - 0xC0000000)
    {
        __kernel_rw = .;
        *(.data)
    }

    .bss : AT (ADDR(.bss) - 0xC0000000)
    {
        __kernel_bss = .;
        *(.bss)
    }

    __kernel_end = .;

    /DISCARD/ :
    {
        *(.fini_array*)
        *(.comment)
        *(.eh_frame)
    }
}
