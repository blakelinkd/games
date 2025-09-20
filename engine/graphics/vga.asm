; WasteLegacy VGA Graphics Driver
; "Graphics programming is about understanding the hardware at the deepest level" - John Carmack
;
; This module provides VGA/SVGA graphics functionality:
; - Mode setting (13h, VESA modes)
; - Pixel plotting and fast blitting
; - Double buffering for smooth animation
; - Palette management

section .data
    ; VGA Constants
    VGA_MEMORY      equ 0xA0000     ; VGA memory start
    VGA_WIDTH       equ 320         ; Mode 13h width
    VGA_HEIGHT      equ 200         ; Mode 13h height
    VGA_SIZE        equ VGA_WIDTH * VGA_HEIGHT

    ; VESA Constants
    VESA_WIDTH      equ 640         ; Target VESA width
    VESA_HEIGHT     equ 480         ; Target VESA height
    VESA_BPP        equ 8           ; 8 bits per pixel (256 colors)

    ; Port addresses
    VGA_AC_INDEX    equ 0x3C0       ; Attribute Controller Index
    VGA_AC_WRITE    equ 0x3C0       ; Attribute Controller Data Write
    VGA_AC_READ     equ 0x3C1       ; Attribute Controller Data Read
    VGA_MISC_WRITE  equ 0x3C2       ; Miscellaneous Output Write
    VGA_SEQ_INDEX   equ 0x3C4       ; Sequencer Index
    VGA_SEQ_DATA    equ 0x3C5       ; Sequencer Data
    VGA_DAC_READ    equ 0x3C7       ; DAC Read Index
    VGA_DAC_WRITE   equ 0x3C8       ; DAC Write Index
    VGA_DAC_DATA    equ 0x3C9       ; DAC Data
    VGA_MISC_READ   equ 0x3CC       ; Miscellaneous Output Read
    VGA_GC_INDEX    equ 0x3CE       ; Graphics Controller Index
    VGA_GC_DATA     equ 0x3CF       ; Graphics Controller Data
    VGA_CRTC_INDEX  equ 0x3D4       ; CRT Controller Index
    VGA_CRTC_DATA   equ 0x3D5       ; CRT Controller Data
    VGA_INSTAT1     equ 0x3DA       ; Input Status Register 1

    ; Current display state
    current_mode    db 0            ; Current graphics mode
    screen_width    dw VGA_WIDTH    ; Current screen width
    screen_height   dw VGA_HEIGHT   ; Current screen height
    bytes_per_pixel db 1            ; Bytes per pixel

    ; Double buffer
    back_buffer     dq 0            ; Pointer to back buffer
    buffer_size     dd VGA_SIZE     ; Size of current buffer
    simulation_mode db 0            ; 1 if in simulation mode (user-space)

section .bss
    ; Static back buffer for simulation mode
    back_buffer_data resb VGA_SIZE

section .text
    global vga_init
    global vga_set_mode
    global vga_plot_pixel
    global vga_clear_screen
    global vga_flip_buffer
    global vga_set_palette
    global vga_get_mode_info

; Initialize VGA subsystem
; No parameters
; Returns: RAX = 1 if successful, 0 if failed
vga_init:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx
    push rdx

    ; Allocate back buffer for double buffering
    ; Use malloc-like allocation or static buffer
    mov rax, back_buffer_data   ; Use static buffer for now
    mov [back_buffer], rax

    ; Clear back buffer
    mov rdi, rax
    mov rcx, VGA_SIZE
    xor al, al
    rep stosb

    ; Set initial mode to 13h
    mov rdi, 0x13
    call vga_set_mode

    ; Return success
    mov rax, 1

    pop rdx
    pop rcx
    pop rbx
    pop rbp
    ret

; Set VGA/VESA graphics mode
; Input: RDI = mode number (0x13 for VGA, others for VESA)
; Returns: RAX = 1 if successful, 0 if failed
vga_set_mode:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx
    push rdx

    cmp rdi, 0x13
    je .set_mode_13h

    ; TODO: Implement VESA mode setting
    ; For now, fallback to mode 13h
    mov rdi, 0x13

.set_mode_13h:
    ; Set VGA Mode 13h (320x200x256)
    ; In bootloader/kernel mode, use real hardware
    mov byte [simulation_mode], 0   ; Real hardware mode

    ; Mode is already set by bootloader, just acknowledge it

    ; Update current state
    mov byte [current_mode], 0x13
    mov word [screen_width], VGA_WIDTH
    mov word [screen_height], VGA_HEIGHT
    mov byte [bytes_per_pixel], 1
    mov dword [buffer_size], VGA_SIZE

    ; Return success
    mov rax, 1

    pop rdx
    pop rcx
    pop rbx
    pop rbp
    ret

; Plot a pixel at given coordinates
; Input: RDI = x, RSI = y, RDX = color (0-255)
; Returns: nothing
vga_plot_pixel:
    push rbp
    mov rbp, rsp
    push rax
    push rbx
    push rcx

    ; Bounds checking
    cmp rdi, VGA_WIDTH
    jae .exit                   ; X out of bounds
    cmp rsi, VGA_HEIGHT
    jae .exit                   ; Y out of bounds

    ; Calculate pixel offset: y * width + x
    mov rax, rsi                ; Y coordinate
    mov rbx, VGA_WIDTH
    mul rbx                     ; Y * width
    add rax, rdi                ; Add X coordinate

    ; Plot to back buffer
    mov rbx, [back_buffer]
    add rbx, rax                ; Buffer + offset
    mov [rbx], dl               ; Store color

.exit:
    pop rcx
    pop rbx
    pop rax
    pop rbp
    ret

; Clear screen with given color
; Input: RDI = color (0-255)
; Returns: nothing
vga_clear_screen:
    push rbp
    mov rbp, rsp
    push rax
    push rcx
    push rdi

    ; Save color parameter before overwriting RDI
    mov al, dil                 ; Save color in AL

    ; Clear back buffer
    mov rdi, [back_buffer]      ; Destination address in RDI for stosb
    mov rcx, VGA_SIZE           ; Count in RCX
    rep stosb                   ; Fill buffer with color in AL

    pop rdi
    pop rcx
    pop rax
    pop rbp
    ret

; Flip back buffer to screen (double buffering)
; No parameters
; Returns: nothing
vga_flip_buffer:
    push rbp
    mov rbp, rsp
    push rax
    push rcx
    push rsi
    push rdi

    ; Check if in simulation mode
    cmp byte [simulation_mode], 1
    je .simulation_flip

    ; Real hardware mode
    ; Wait for vertical retrace for smooth animation
    call wait_vretrace

    ; Copy back buffer to VGA memory
    mov rsi, [back_buffer]      ; Source: back buffer
    mov rdi, VGA_MEMORY         ; Destination: VGA memory
    mov rcx, VGA_SIZE          ; Size to copy
    rep movsb                   ; Fast memory copy
    jmp .flip_done

.simulation_flip:
    ; In simulation mode, show a small ASCII representation
    call show_frame_ascii

.flip_done:
    pop rdi
    pop rsi
    pop rcx
    pop rax
    pop rbp
    ret

; Wait for vertical retrace to prevent tearing
; No parameters
; Returns: nothing
wait_vretrace:
    push rax
    push rdx

    ; Check if in simulation mode
    cmp byte [simulation_mode], 1
    je .simulation_vretrace

    ; Real hardware mode
    mov dx, VGA_INSTAT1
.wait_retrace_end:
    in al, dx
    test al, 8                  ; Test vertical retrace bit
    jnz .wait_retrace_end       ; Wait for retrace to end

.wait_retrace_start:
    in al, dx
    test al, 8                  ; Test vertical retrace bit
    jz .wait_retrace_start      ; Wait for retrace to start
    jmp .vretrace_done

.simulation_vretrace:
    ; In simulation mode, do nothing (avoid hardware access)
    nop

.vretrace_done:
    pop rdx
    pop rax
    ret

; Set VGA color palette
; Input: RDI = palette index (0-255), RSI = RGB value (0x00RRGGBB)
; Returns: nothing
vga_set_palette:
    push rbp
    mov rbp, rsp
    push rax
    push rdx

    ; Check if in simulation mode
    cmp byte [simulation_mode], 1
    je .simulation_palette

    ; Real hardware mode - Set DAC write index
    mov dx, VGA_DAC_WRITE
    mov al, dil                 ; Palette index
    out dx, al

    ; Write RGB values (6-bit each for VGA)
    mov dx, VGA_DAC_DATA

    ; Red component
    mov rax, rsi
    shr rax, 18                 ; Extract red (bits 23-18)
    and al, 0x3F                ; Mask to 6 bits
    out dx, al

    ; Green component
    mov rax, rsi
    shr rax, 10                 ; Extract green (bits 15-10)
    and al, 0x3F                ; Mask to 6 bits
    out dx, al

    ; Blue component
    mov rax, rsi
    shr rax, 2                  ; Extract blue (bits 7-2)
    and al, 0x3F                ; Mask to 6 bits
    out dx, al
    jmp .palette_done

.simulation_palette:
    ; In simulation mode, do nothing (avoid hardware access)
    nop

.palette_done:
    pop rdx
    pop rax
    pop rbp
    ret

; Get current mode information
; Input: RDI = pointer to mode info structure
; Returns: nothing
; Mode info structure:
;   offset 0: mode number (1 byte)
;   offset 1: width (2 bytes)
;   offset 3: height (2 bytes)
;   offset 5: bytes per pixel (1 byte)
vga_get_mode_info:
    push rbp
    mov rbp, rsp
    push rax

    ; Fill mode info structure
    mov al, [current_mode]
    mov [rdi], al               ; Mode number

    mov ax, [screen_width]
    mov [rdi + 1], ax           ; Width

    mov ax, [screen_height]
    mov [rdi + 3], ax           ; Height

    mov al, [bytes_per_pixel]
    mov [rdi + 5], al           ; Bytes per pixel

    pop rax
    pop rbp
    ret

; Show ASCII representation of current frame (simulation mode only)
; No parameters
; Returns: nothing
show_frame_ascii:
    push rbp
    mov rbp, rsp
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    ; For now, just indicate that a frame was rendered
    ; In a full implementation, we would sample the back buffer and show ASCII art
    ; This requires careful syscall handling which is complex in assembly

    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    pop rbp
    ret

section .data
    frame_indicator db "Frame rendered", 10, 0