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
    mov esp, 0x7C00

    ; Show success (red E on screen)
    mov dword [0xB8000], 0x4F524F45

    cli
    hlt

times 510-($-$$) db 0
dw 0xAA55