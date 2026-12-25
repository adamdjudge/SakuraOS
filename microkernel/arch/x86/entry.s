; ==============================================================================
; The SakuraOS Kernel
; Copyright 2026 Adam Judge
; ==============================================================================

extern __kernel_base_phys
extern __kernel_rw
extern __kernel_bss
extern __kernel_end
extern start

; ==============================================================================
; Multiboot Header
; ==============================================================================

MULTIBOOT_PAGE_ALIGN   equ 0x1
MULTIBOOT_MEMORY_INFO  equ 0x2

MULTIBOOT_HEADER_MAGIC equ 0x1BADB002
MULTIBOOT_HEADER_FLAGS equ MULTIBOOT_PAGE_ALIGN | MULTIBOOT_MEMORY_INFO

section .multiboot
align 4
    dd MULTIBOOT_HEADER_MAGIC
    dd MULTIBOOT_HEADER_FLAGS
    dd -(MULTIBOOT_HEADER_MAGIC + MULTIBOOT_HEADER_FLAGS)

; ==============================================================================
; *** Entry point from bootloader ***
; By now the bootloader has already enabled A20 and entered protected mode, and
; the kernel is loaded at physical address 0x100000. However, the kernel expects
; to be virtually mapped to 0xC0100000, so the first thing to do here is set up
; paging and perform a remap. This is actually done by contiguously mapping the
; bottom 512 MiB of physical memory to 0xC0000000.
; ==============================================================================

VIRT_OFFSET   equ 0xC0000000

PAGE_PRESENT  equ 0x1
PAGE_WRITABLE equ 0x2

section .entry.text exec
bits 32

global _entry
_entry:
    ; Stash Multiboot parameters, adjusting the info struct pointer for the
    ; virtual mapping.
    add ebx, VIRT_OFFSET
    push ebx
    push eax

    ; Zero out the BSS.
    mov edi, __kernel_bss - VIRT_OFFSET
    mov ecx, __kernel_end
    sub ecx, __kernel_bss
    shr ecx, 2
    add ecx, 1
    xor eax, eax
    rep stosd

    ; Fill in the page directory so that the entries for 0xC0000000 - 0xDFFFFFFF
    ; point to the initial page tables.
    mov edi, init_page_dir - VIRT_OFFSET + 768 * 4
    mov eax, init_page_tables - VIRT_OFFSET
    or eax, PAGE_PRESENT | PAGE_WRITABLE
    mov ecx, 128
.dir_loop:
    stosd
    add eax, 4096
    loop .dir_loop

    ; Fill in the page tables to map the first 512 MiB of physical memory.
    mov edi, init_page_tables - VIRT_OFFSET
    mov eax, 0x00000000 | PAGE_PRESENT | PAGE_WRITABLE
    mov ecx, 128 * 1024
.tables_loop:
    ; Write-protect kernel .text and .rodata segments.
    cmp eax, __kernel_base_phys
    jl .skip_clear_w
    and eax, ~PAGE_WRITABLE
.skip_clear_w:
    ; Mark .data and .bss segments writable.
    cmp eax, __kernel_rw - VIRT_OFFSET
    jl .skip_set_w
    or eax, PAGE_WRITABLE
.skip_set_w:
    stosd
    add eax, 4096
    loop .tables_loop

    ; Identity-map the bottom 4 MiB of memory, which contains this code, so that
    ; paging can be safely enabled. It will be unmapped afterwards.
    mov eax, init_page_tables - VIRT_OFFSET
    or eax, PAGE_PRESENT
    mov [init_page_dir - VIRT_OFFSET], eax

    ; Load the page directory into CR3.
    mov eax, init_page_dir - VIRT_OFFSET
    mov cr3, eax

    ; Enable virtual address translation and set the Write Protect bit.
    mov eax, cr0
    or eax, 0x80010000
    mov cr0, eax

    ; Jump to remapped code.
    jmp remap_done

section .text
remap_done:
    ; Now unmap the bottom 4 MiB identiy mapping, and reset CR3 to flush the TLB
    ; and invalidate entries for that mapping.
    mov dword [init_page_dir], 0
    mov eax, cr3
    mov cr3, eax

    ; Get CPUID processor info.
    xor eax, eax
    cpuid
    mov [cpuid_vendor], ebx
    mov [cpuid_vendor+4], edx
    mov [cpuid_vendor+8], ecx

    mov eax, 0x80000002
    cpuid
    mov [cpuid_brand], eax
    mov [cpuid_brand+4], ebx
    mov [cpuid_brand+8], ecx
    mov [cpuid_brand+12], edx

    mov eax, 0x80000003
    cpuid
    mov [cpuid_brand+16], eax
    mov [cpuid_brand+20], ebx
    mov [cpuid_brand+24], ecx
    mov [cpuid_brand+28], edx

    mov eax, 0x80000004
    cpuid
    mov [cpuid_brand+32], eax
    mov [cpuid_brand+36], ebx
    mov [cpuid_brand+40], ecx
    mov [cpuid_brand+44], edx

    mov eax, 0x16
    cpuid
    mov [cpuid_base_freq], ax

    ; Retrieve Multiboot parameters to pass to C code.
    add esp, VIRT_OFFSET
    pop eax
    pop ebx

    ; Set up the kernel initialization stack and call the C entry point.
    mov esp, init_stack + 1024
    push ebx
    push eax
    call start

.halt:
    hlt
    jmp .halt

; ==============================================================================
; BSS Structures and Variables
; ==============================================================================

section .bss
alignb 4096

; Initial page directory and page tables
init_page_dir:     resb 4096
init_page_tables:  resb 128 * 4096

; Initial kernel stack
init_stack: resb 1024

alignb 4

; CPUID data
global cpuid_vendor
cpuid_vendor:     resb 13
global cpuid_brand
cpuid_brand:      resb 49
global cpuid_base_freq
cpuid_base_freq:  resw 1
