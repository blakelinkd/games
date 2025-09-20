; WasteLegacy Bdizzle Splash Bootloader (Compact Version)
; Custom bootloader with Bdizzle branding and purple theme

[BITS 16]
[ORG 0x7C00]

jmp short start
nop

; Minimal BPB for compatibility
times 33 db 0

start:
    ; Set up segments
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00

    ; Set 80x25 color text mode
    mov ax, 0x0003
    int 0x10

    ; Create purple splash screen
    call create_splash

    ; Play beep
    call play_beep

    ; Wait
    call delay

    ; Set VGA graphics mode first for debugging
    mov ax, 0x0013      ; VGA mode 13h (320x200x256)
    int 0x10

    ; Clear VGA screen to dark blue
    mov ax, 0xA000
    mov es, ax
    xor di, di
    mov cx, 320*200
    mov al, 1           ; Dark blue
    rep stosb

    ; Draw a white pixel to show we're alive
    mov bx, 0xA000
    mov es, bx
    mov bx, (100*320 + 160)
    mov byte [es:bx], 0x0F  ; White pixel at center

    ; Load kernel from disk
    call load_kernel

    ; Draw another pixel to show loading completed
    mov bx, (120*320 + 160)
    mov byte [es:bx], 0x0E  ; Yellow pixel

    ; Enter protected mode setup
    lgdt [gdt_desc]
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    jmp 0x08:protected_mode

create_splash:
    ; Fill screen with purple background
    mov ax, 0xB800
    mov es, ax
    xor di, di
    mov cx, 2000        ; 80x25 screen
    mov ax, 0x5520      ; Purple bg, space
.fill:
    stosw
    loop .fill

    ; Draw "Bdizzle" centered with shadow
    mov di, (13*80+37)*2  ; Shadow position
    mov si, text
    mov ah, 0x58          ; Dark gray on purple
    call draw_text

    mov di, (12*80+36)*2  ; Main position
    mov si, text
    mov ah, 0x5F          ; Bright white on purple
    call draw_text

    ; Add sparkles
    mov di, (12*80+33)*2
    mov ax, 0x5F2A
    stosw
    mov di, (12*80+44)*2
    stosw
    ret

draw_text:
.loop:
    lodsb
    test al, al
    jz .done
    stosw
    jmp .loop
.done:
    ret

play_beep:
    mov al, 0xB6
    out 0x43, al
    mov ax, 2000
    out 0x42, al
    mov al, ah
    out 0x42, al
    in al, 0x61
    or al, 3
    out 0x61, al
    call delay
    and al, 0xFC
    out 0x61, al
    ret

delay:
    mov cx, 0x8000
.loop:
    loop .loop
    ret

; Load kernel from disk sectors 2+ to memory at 0x100000
load_kernel:
    push ax
    push bx
    push cx
    push dx
    push es

    ; Set up for loading at 0x10000 (64KB boundary)
    mov ax, 0x1000
    mov es, ax
    xor bx, bx          ; ES:BX = 0x10000

    ; Load multiple sectors (adjust count as needed)
    mov ah, 0x02        ; BIOS read sector function
    mov al, 10          ; Read 10 sectors (5KB kernel)
    mov ch, 0x00        ; Cylinder 0
    mov dh, 0x00        ; Head 0
    mov cl, 0x02        ; Start from sector 2 (after bootloader)
    mov dl, 0x00        ; Drive 0x00 (floppy disk for QEMU)
    int 0x13            ; BIOS disk interrupt
    jc .load_error

    ; Copy loaded kernel from 0x10000 to 0x100000 (1MB)
    ; This is done in protected mode, so we'll do it after mode switch
    jmp .load_done

.load_error:
    ; Simple error handling - just continue
    nop

.load_done:
    pop es
    pop dx
    pop cx
    pop bx
    pop ax
    ret

text db 'Bdizzle', 0

; Simple GDT
gdt_start:
    dq 0                    ; Null descriptor
    dw 0xFFFF, 0x0000, 0x9A00, 0x00CF ; Code segment
    dw 0xFFFF, 0x0000, 0x9200, 0x00CF ; Data segment
gdt_end:

gdt_desc:
    dw gdt_end - gdt_start - 1
    dd gdt_start

[BITS 32]
protected_mode:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov esp, 0x90000        ; Set stack higher to avoid conflicts

    ; Draw a red pixel to show we reached protected mode
    mov dword [0xA0000 + (140*320 + 160)], 0x04040404  ; Red pixels

    ; Copy kernel from 0x10000 to 0x100000
    mov esi, 0x10000        ; Source
    mov edi, 0x100000       ; Destination
    mov ecx, 1280           ; Copy 10 sectors (10*512/4 = 1280 dwords)
    rep movsd

    ; Draw a green pixel to show copy completed
    mov dword [0xA0000 + (160*320 + 160)], 0x02020202  ; Green pixels

    ; Jump to loaded kernel
    jmp 0x100000

times 510-($-$$) db 0
dw 0xAA55