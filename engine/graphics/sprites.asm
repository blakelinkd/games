; WasteLegacy 32x32 Sprite Rendering System
; "Graphics programming is about moving pixels as fast as possible" - John Carmack
;
; This module provides 32x32 sprite functionality:
; - Sprite creation and management
; - Fast blitting with transparency support
; - Animation frame handling
; - Memory-efficient sprite storage
; - Clipping and bounds checking

section .data
    ; Sprite system constants
    SPRITE_WIDTH        equ 32          ; Standard sprite width
    SPRITE_HEIGHT       equ 32          ; Standard sprite height
    SPRITE_SIZE         equ SPRITE_WIDTH * SPRITE_HEIGHT  ; 1024 bytes per sprite
    SPRITE_HEADER_SIZE  equ 8           ; Header size in bytes
    SPRITE_TOTAL_SIZE   equ SPRITE_SIZE + SPRITE_HEADER_SIZE  ; 1032 bytes total

    ; Sprite header offsets
    SPRITE_HDR_WIDTH    equ 0           ; Width (1 byte)
    SPRITE_HDR_HEIGHT   equ 1           ; Height (1 byte)
    SPRITE_HDR_FRAMES   equ 2           ; Frame count (1 byte)
    SPRITE_HDR_TRANSP   equ 3           ; Transparency color (1 byte)
    SPRITE_HDR_FLAGS    equ 4           ; Flags (1 byte)
    SPRITE_HDR_CURRENT  equ 5           ; Current frame (1 byte)
    SPRITE_HDR_RESERVED equ 6           ; Reserved (2 bytes)

    ; Sprite flags
    SPRITE_FLAG_ANIMATED    equ 0x01    ; Has multiple frames
    SPRITE_FLAG_TRANSPARENT equ 0x02    ; Uses transparency
    SPRITE_FLAG_MIRRORED    equ 0x04    ; Can be horizontally mirrored

    ; System state
    sprite_system_init  db 0            ; Initialization flag
    sprites_created     dq 0            ; Number of sprites created

    ; Performance counters
    blits_performed     dq 0            ; Total blits performed
    pixels_drawn        dq 0            ; Total pixels drawn

section .text
    global sprite_init
    global sprite_create
    global sprite_blit
    global sprite_blit_transparent
    global sprite_set_pixel
    global sprite_get_pixel
    global sprite_animate
    global sprite_get_stats

    ; External VGA dependencies
    extern vga_plot_pixel

; Initialize sprite system
; Returns: RAX = 1 if successful, 0 if failed
sprite_init:
    push rbp
    mov rbp, rsp

    ; Reset performance counters
    mov qword [sprites_created], 0
    mov qword [blits_performed], 0
    mov qword [pixels_drawn], 0

    ; Mark as initialized
    mov byte [sprite_system_init], 1
    mov rax, 1                  ; Success

    pop rbp
    ret

; Create a new sprite
; Input: RDI = width, RSI = height, RDX = frame_count, RCX = transparent_color
; Returns: RAX = pointer to sprite data (0 if failed)
sprite_create:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx
    push rdx
    push rdi
    push rsi

    ; For now, we only support 32x32 sprites
    cmp rdi, SPRITE_WIDTH
    jne .invalid_size
    cmp rsi, SPRITE_HEIGHT
    jne .invalid_size

    ; Allocate memory for sprite (TODO: use real memory allocator)
    ; For testing, we'll use a static buffer
    ; In real implementation, this would call memory_alloc
    mov rax, sprite_buffer      ; Return static buffer address

    ; Initialize sprite header
    mov byte [rax + SPRITE_HDR_WIDTH], dil      ; Width
    mov byte [rax + SPRITE_HDR_HEIGHT], sil     ; Height
    mov byte [rax + SPRITE_HDR_FRAMES], dl      ; Frame count
    mov byte [rax + SPRITE_HDR_TRANSP], cl      ; Transparency color
    mov byte [rax + SPRITE_HDR_CURRENT], 0      ; Current frame = 0

    ; Set flags based on parameters
    mov bl, 0
    cmp dl, 1                   ; More than 1 frame?
    jle .no_animation
    or bl, SPRITE_FLAG_ANIMATED
.no_animation:
    cmp cl, 0                   ; Has transparency?
    je .no_transparency
    or bl, SPRITE_FLAG_TRANSPARENT
.no_transparency:
    mov [rax + SPRITE_HDR_FLAGS], bl

    ; Clear reserved bytes
    mov word [rax + SPRITE_HDR_RESERVED], 0

    ; Clear sprite data
    push rax
    add rax, SPRITE_HEADER_SIZE ; Point to pixel data
    mov rdi, rax
    mov rcx, SPRITE_SIZE        ; Clear all pixel data
    xor al, al
    rep stosb
    pop rax

    ; Update statistics
    inc qword [sprites_created]
    jmp .exit

.invalid_size:
    xor rax, rax                ; Return NULL for invalid size

.exit:
    pop rsi
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rbp
    ret

; Set pixel in sprite
; Input: RDI = sprite pointer, RSI = x, RDX = y, RCX = color
sprite_set_pixel:
    push rbp
    mov rbp, rsp
    push rax
    push rbx

    ; Bounds checking
    cmp rsi, SPRITE_WIDTH
    jae .exit
    cmp rdx, SPRITE_HEIGHT
    jae .exit

    ; Calculate pixel offset: y * width + x
    mov rax, rdx                ; Y coordinate
    mov rbx, SPRITE_WIDTH
    mul rbx                     ; Y * width
    add rax, rsi                ; Add X coordinate

    ; Set pixel in sprite data
    add rdi, SPRITE_HEADER_SIZE ; Skip header
    add rdi, rax                ; Add pixel offset
    mov [rdi], cl               ; Store color

.exit:
    pop rbx
    pop rax
    pop rbp
    ret

; Get pixel from sprite
; Input: RDI = sprite pointer, RSI = x, RDX = y
; Returns: RAX = color (0 if out of bounds)
sprite_get_pixel:
    push rbp
    mov rbp, rsp
    push rbx

    ; Bounds checking
    cmp rsi, SPRITE_WIDTH
    jae .out_of_bounds
    cmp rdx, SPRITE_HEIGHT
    jae .out_of_bounds

    ; Calculate pixel offset: y * width + x
    mov rax, rdx                ; Y coordinate
    mov rbx, SPRITE_WIDTH
    mul rbx                     ; Y * width
    add rax, rsi                ; Add X coordinate

    ; Get pixel from sprite data
    add rdi, SPRITE_HEADER_SIZE ; Skip header
    add rdi, rax                ; Add pixel offset
    movzx rax, byte [rdi]       ; Load color
    jmp .exit

.out_of_bounds:
    xor rax, rax                ; Return 0 for out of bounds

.exit:
    pop rbx
    pop rbp
    ret

; Blit sprite to screen (no transparency)
; Input: RDI = sprite pointer, RSI = screen_x, RDX = screen_y
sprite_blit:
    push rbp
    mov rbp, rsp
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    ; Save screen coordinates
    mov r8, rsi                 ; Screen X
    mov r9, rdx                 ; Screen Y

    ; Get sprite data pointer
    mov rbx, rdi
    add rbx, SPRITE_HEADER_SIZE ; Point to pixel data

    ; Blit all pixels
    xor r10, r10                ; Y counter
.blit_y_loop:
    cmp r10, SPRITE_HEIGHT
    jae .blit_done

    xor r11, r11                ; X counter
.blit_x_loop:
    cmp r11, SPRITE_WIDTH
    jae .next_row

    ; Calculate screen coordinates
    mov rdi, r8                 ; Screen X
    add rdi, r11                ; Add sprite X offset
    mov rsi, r9                 ; Screen Y
    add rsi, r10                ; Add sprite Y offset

    ; Check screen bounds (320x200)
    cmp rdi, 320
    jae .next_pixel
    cmp rsi, 200
    jae .next_pixel

    ; Get pixel color from sprite using safe multiplication
    mov rax, r10                ; Y coordinate
    mov rdx, SPRITE_WIDTH
    mul rdx                     ; Y * width (result in RAX, RDX may be modified)
    add rax, r11                ; Add X coordinate
    movzx rcx, byte [rbx + rax] ; Get pixel color

    ; Plot pixel
    mov rdi, r8                 ; Screen X + offset already in rdi/rsi
    add rdi, r11
    mov rsi, r9
    add rsi, r10
    mov rdx, rcx                ; color in rdx
    call vga_plot_pixel

    ; Update pixel counter
    inc qword [pixels_drawn]

.next_pixel:
    inc r11
    jmp .blit_x_loop

.next_row:
    inc r10
    jmp .blit_y_loop

.blit_done:
    ; Update blit counter
    inc qword [blits_performed]

    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    pop rbp
    ret

; Blit sprite to screen with transparency
; Input: RDI = sprite pointer, RSI = screen_x, RDX = screen_y, RCX = transparent_color
sprite_blit_transparent:
    push rbp
    mov rbp, rsp
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    push r12

    ; Save parameters
    mov r8, rsi                 ; Screen X
    mov r9, rdx                 ; Screen Y
    mov r10, rcx                ; Transparent color

    ; Get sprite data pointer
    mov rbx, rdi
    add rbx, SPRITE_HEADER_SIZE ; Point to pixel data

    ; Blit all pixels
    xor r11, r11                ; Y counter
.blit_y_loop:
    cmp r11, SPRITE_HEIGHT
    jae .blit_done

    xor r12, r12                ; X counter
.blit_x_loop:
    cmp r12, SPRITE_WIDTH
    jae .next_row

    ; Calculate screen coordinates
    mov rdi, r8                 ; Screen X
    add rdi, r12                ; Add sprite X offset
    mov rsi, r9                 ; Screen Y
    add rsi, r11                ; Add sprite Y offset

    ; Check screen bounds (320x200)
    cmp rdi, 320
    jae .next_pixel
    cmp rsi, 200
    jae .next_pixel

    ; Get pixel color from sprite using safe multiplication
    mov rax, r11                ; Y coordinate
    mov rdx, SPRITE_WIDTH
    mul rdx                     ; Y * width (result in RAX, RDX may be modified)
    add rax, r12                ; Add X coordinate
    movzx rcx, byte [rbx + rax] ; Get pixel color

    ; Skip transparent pixels
    cmp rcx, r10                ; Compare with transparent color
    je .next_pixel

    ; Plot pixel
    mov rdi, r8                 ; Screen X + offset already in rdi/rsi
    add rdi, r12
    mov rsi, r9
    add rsi, r11
    mov rdx, rcx                ; color in rdx
    call vga_plot_pixel

    ; Update pixel counter
    inc qword [pixels_drawn]

.next_pixel:
    inc r12
    jmp .blit_x_loop

.next_row:
    inc r11
    jmp .blit_y_loop

.blit_done:
    ; Update blit counter
    inc qword [blits_performed]

    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    pop rbp
    ret

; Animate sprite (set current frame)
; Input: RDI = sprite pointer, RSI = frame number
sprite_animate:
    push rbp
    mov rbp, rsp
    push rax

    ; Check if sprite has animation
    movzx rax, byte [rdi + SPRITE_HDR_FLAGS]
    test rax, SPRITE_FLAG_ANIMATED
    jz .exit

    ; Check frame bounds
    movzx rax, byte [rdi + SPRITE_HDR_FRAMES]
    cmp rsi, rax
    jae .exit

    ; Set current frame
    mov [rdi + SPRITE_HDR_CURRENT], sil

.exit:
    pop rax
    pop rbp
    ret

; Get sprite system statistics
; Input: RDI = pointer to stats structure
; Stats structure (32 bytes):
;   offset 0: sprites_created (8 bytes)
;   offset 8: blits_performed (8 bytes)
;   offset 16: pixels_drawn (8 bytes)
;   offset 24: reserved (8 bytes)
sprite_get_stats:
    push rbp
    mov rbp, rsp
    push rax

    mov rax, [sprites_created]
    mov [rdi], rax

    mov rax, [blits_performed]
    mov [rdi + 8], rax

    mov rax, [pixels_drawn]
    mov [rdi + 16], rax

    mov qword [rdi + 24], 0     ; Reserved

    pop rax
    pop rbp
    ret

section .bss
    ; Static sprite buffer for testing (in real implementation, use dynamic allocation)
    sprite_buffer resb SPRITE_TOTAL_SIZE