; WasteLegacy Kernel Entry Point
; Boots into the actual WasteLegacy game with ESC key support

[BITS 32]

section .text
    global _start
    extern game_main_loop

_start:
    ; ------------------------------
    ; 32-bit setup and switch to long mode (64-bit)
    ; ------------------------------
    ; Load temporary 64-bit capable GDT
    lgdt [gdt_descriptor]

    ; Load data segments (still in 32-bit protected mode)
    mov ax, 0x10        ; Data segment selector
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov esp, 0x90000    ; 32-bit stack pointer

    ; Enable PAE (CR4.PAE = 1)
    mov eax, cr4
    or eax, 1 << 5
    mov cr4, eax

    ; Set up identity-mapped 2MB page for low memory and kernel region
    ; Zero tables
    mov edi, pml4_table
    mov ecx, 4096/4
    xor eax, eax
    rep stosd
    mov edi, pdpt_table
    mov ecx, 4096/4
    xor eax, eax
    rep stosd
    mov edi, pd_table
    mov ecx, 4096/4
    xor eax, eax
    rep stosd

    ; pml4[0] -> pdpt
    mov eax, pdpt_table
    or eax, 0x03             ; P|RW
    mov [pml4_table], eax

    ; pdpt[0] -> pd
    mov eax, pd_table
    or eax, 0x03             ; P|RW
    mov [pdpt_table], eax

    ; pd[0] 2MB page: base=0x000000, P|RW|PS
    mov eax, 0x00000083      ; PS(1<<7) | RW | P
    mov [pd_table], eax

    ; Load CR3 with PML4
    mov eax, pml4_table
    mov cr3, eax

    ; Enable long mode: set EFER.LME (bit 8)
    mov ecx, 0xC0000080      ; EFER
    rdmsr
    bts eax, 8               ; set LME
    wrmsr

    ; Enable paging (CR0.PG = 1)
    mov eax, cr0
    or eax, 1 << 31
    mov cr0, eax

    ; Far jump to 64-bit code segment to enter long mode
    jmp 0x08:long_mode_start

[BITS 64]
long_mode_start:
    ; Reload data segments with 64-bit data selector
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax

    ; Set 64-bit stack
    mov rsp, 0x0000000000090000

    ; Small delay for stability
    call delay

    ; Run the actual game in 64-bit mode
    call game_main_loop

    ; If game exits (ESC pressed), request QEMU to exit via isa-debug-exit
    ; Requires launching QEMU with: -device isa-debug-exit,iobase=0x501,iosize=0x01
    mov dx, 0x501
    mov al, 0x2A            ; non-zero exit code for visibility
    out dx, al

    ; Fallback: Halt system gracefully if QEMU doesn't exit
.infinite_loop:
    hlt
    jmp .infinite_loop

; Draw demo graphics to show VGA is working
draw_demo_graphics:
    ; Clear screen to dark blue
    mov edi, 0xA0000    ; VGA memory
    mov ecx, 320*200    ; Screen size
    mov al, 1           ; Dark blue color
    rep stosb

    ; Draw some colored lines
    mov edi, 0xA0000 + (50*320 + 50)  ; Start position
    mov ecx, 220        ; Line length
    mov al, 15          ; White color
.draw_line1:
    mov [edi], al
    inc edi
    loop .draw_line1

    ; Draw vertical line
    mov edi, 0xA0000 + (50*320 + 160)  ; Middle of screen
    mov ecx, 100        ; Line height
    mov al, 14          ; Yellow color
.draw_line2:
    mov [edi], al
    add edi, 320        ; Next row
    loop .draw_line2

    ; Draw some sprites/pixels in different colors
    mov ebx, 0          ; Counter
.draw_pixels:
    ; Calculate position
    mov eax, ebx
    and eax, 0xFF       ; X position
    add eax, 80
    mov edx, ebx
    shr edx, 8
    and edx, 0xFF       ; Y position
    add edx, 80

    ; Calculate VGA offset
    mov edi, edx
    imul edi, 320
    add edi, eax
    add edi, 0xA0000

    ; Set color based on position
    mov eax, ebx
    and eax, 0xF
    add eax, 2          ; Colors 2-17
    mov [edi], al

    inc ebx
    cmp ebx, 0x4000     ; Draw many pixels
    jl .draw_pixels

    ret

; Simple delay routine
delay:
    mov ecx, 0x1000000
.delay_loop:
    loop .delay_loop
    ret

section .data
    kernel_msg db 'WasteLegacy Game Starting... (Use WASD to move, ESC to exit)', 0
    shutdown_msg db 'Game exited gracefully via ESC key. System halted.', 0

; ------------------------------
; GDT for Long Mode (64-bit code/data)
; ------------------------------
section .rodata
align 8
gdt64:
    dq 0x0000000000000000          ; null
    dq 0x00AF9A000000FFFF          ; 0x08: 64-bit code segment (L bit set via flags)
    dq 0x00AF92000000FFFF          ; 0x10: data segment

gdt_descriptor:
    dw gdt_end - gdt64 - 1
    dq gdt64
gdt_end:

; ------------------------------
; Paging structures (identity map first 2MB)
; ------------------------------
section .bss
align 4096
pml4_table:   resb 4096
align 4096
pdpt_table:   resb 4096
align 4096
pd_table:     resb 4096