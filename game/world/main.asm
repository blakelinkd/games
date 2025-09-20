; WasteLegacy Main Game Loop
; "The game loop is the heartbeat of interactive software" - John Carmack
;
; This module provides the core game loop functionality:
; - Initialize all game systems (graphics, input, audio)
; - Main update/render cycle with fixed timestep
; - Input handling and player controls
; - Game state management (running/paused/shutdown)
; - Integration point for all game systems

section .data
    ; Game state constants
    GAME_STATE_STOPPED      equ 0
    GAME_STATE_RUNNING      equ 1
    GAME_STATE_PAUSED       equ 2

    ; Timing constants (for future frame rate control)
    TARGET_FPS              equ 30
    FRAME_TIME_MS           equ 1000 / TARGET_FPS

    ; Game state variables
    game_state              db GAME_STATE_STOPPED
    game_initialized        db 0
    frame_counter           dq 0

    ; Player state (basic for now)
    player_x                dw 160      ; Screen center X (320/2)
    player_y                dw 100      ; Screen center Y (200/2)
    player_color            db 15       ; White color

    ; Input state
    last_key_pressed        db 0
    movement_speed          db 1        ; Pixels per movement (slower, more controllable)

    ; Sprite state
    player_sprite           dq 0        ; Pointer to player sprite

section .text
    global game_init
    global game_update
    global game_render
    global game_is_running
    global game_shutdown
    global game_handle_input
    global game_main_loop

    ; External dependencies
    extern keyboard_init
    extern keyboard_get_scancode
    extern keyboard_scancode_to_ascii
    extern keyboard_is_key_pressed
    extern sprite_init
    extern sprite_create
    extern sprite_set_pixel
    extern sprite_blit
    extern serial_init
    extern serial_write_str
    extern serial_write_hex8
    extern serial_crlf
    extern vga_init
    extern vga_set_mode
    extern vga_plot_pixel
    extern vga_clear_screen
    extern vga_flip_buffer
    extern memory_init

; Initialize game systems
; Returns: RAX = 1 if successful, 0 if failed
game_init:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx

    ; Initialize serial first so logs are visible
    call serial_init
    mov rdi, log_boot
    call serial_write_str
    call serial_crlf

    ; Check if already initialized
    cmp byte [game_initialized], 1
    je .already_initialized

    ; Initialize VGA graphics system
    mov rdi, log_init_vga
    call serial_write_str
    call serial_crlf
    call vga_init
    test rax, rax
    jnz .vga_ok
    mov rdi, log_fail_vga
    call serial_write_str
    call serial_crlf
    jmp .init_failed
.vga_ok:

    ; Set graphics mode (320x200x256)
    mov rdi, 0x13
    call vga_set_mode
    test rax, rax
    jnz .mode_ok
    mov rdi, log_fail_mode
    call serial_write_str
    call serial_crlf
    jmp .init_failed
.mode_ok:

    ; Initialize keyboard system
    mov rdi, log_init_kbd
    call serial_write_str
    call serial_crlf
    call keyboard_init
    test rax, rax
    jnz .kbd_ok
    mov rdi, log_fail_kbd
    call serial_write_str
    call serial_crlf
    jmp .init_failed
.kbd_ok:

    ; Initialize memory system (moved after VGA/keyboard to avoid conflicts)
    call memory_init

    ; Clear screen to black
    mov rdi, 0              ; Black color
    call vga_clear_screen

    ; Initialize player at center of screen
    mov word [player_x], 160
    mov word [player_y], 100
    mov byte [player_color], 15     ; White

    ; Reset frame counter
    mov qword [frame_counter], 0

    ; Serial already initialized above

    ; Initialize sprite system and create player sprite (32x32)
    mov rdi, log_init_sprite
    call serial_write_str
    call serial_crlf
    call sprite_init
    mov rdi, 32             ; width
    mov rsi, 32             ; height
    mov rdx, 1              ; frames
    mov rcx, 0              ; transparent color (0=none for solid)
    call sprite_create
    test rax, rax
    jnz .sprite_ok
    mov rdi, log_fail_sprite
    call serial_write_str
    call serial_crlf
    jmp .init_failed
.sprite_ok:
    mov [player_sprite], rax

    ; Fill the sprite with a solid bright white for visibility
    push rax                ; save sprite ptr
    mov rdi, rax            ; sprite ptr
    xor r11, r11            ; y=0
.spr_y_loop:
    cmp r11, 32
    jae .spr_done
    xor r10, r10            ; x=0
.spr_x_loop:
    cmp r10, 32
    jae .spr_next_row
    mov rcx, 15             ; solid white
.set_px:
    mov rsi, r10
    mov rdx, r11
    call sprite_set_pixel
    inc r10
    jmp .spr_x_loop
.spr_next_row:
    inc r11
    jmp .spr_y_loop
.spr_done:
    pop rax                 ; restore

    ; Mark as initialized and running
    mov byte [game_initialized], 1
    mov byte [game_state], GAME_STATE_RUNNING
    mov rdi, log_init_done
    call serial_write_str
    call serial_crlf

.already_initialized:
    mov rax, 1              ; Success
    jmp .exit

.init_failed:
    mov rax, 0              ; Failure
    mov rdi, log_init_fail
    call serial_write_str
    call serial_crlf

.exit:
    pop rcx
    pop rbx
    pop rbp
    ret

section .rodata
    log_boot db '[BOOT] Game init', 0
    log_sc   db '[SC] 0x', 0
    log_w    db '[W] move up', 0
    log_a    db '[A] move left', 0
    log_s    db '[S] move down', 0
    log_d    db '[D] move right', 0
    log_esc  db '[ESC] shutdown', 0
    log_init_vga   db '[INIT] vga_init', 0
    log_fail_vga   db '[FAIL] vga_init', 0
    log_fail_mode  db '[FAIL] vga_set_mode 0x13', 0
    log_init_kbd   db '[INIT] keyboard_init', 0
    log_fail_kbd   db '[FAIL] keyboard_init', 0
    log_init_sprite db '[INIT] sprite_init', 0
    log_fail_sprite db '[FAIL] sprite_create', 0
    log_init_done  db '[OK] init complete, running', 0
    log_init_fail  db '[FAIL] game_init failed', 0
    log_not_running db '[STATE] not running, exiting loop', 0

; Main game update logic
game_update:
    push rbp
    mov rbp, rsp
    push rax
    push rbx

    ; Check if game is running
    cmp byte [game_state], GAME_STATE_RUNNING
    jne .not_running

    ; Handle input first
    call game_handle_input

    ; Update frame counter
    inc qword [frame_counter]

    ; TODO: Update game entities, physics, AI, etc.
    ; For now, just ensure player stays on screen

    ; Clamp player X position (keep 32x32 sprite fully on screen)
    mov ax, [player_x]
    cmp ax, 0
    jl .clamp_x_min
    cmp ax, 288             ; 320 - 32 = 288
    jg .clamp_x_max
    jmp .x_ok

.clamp_x_min:
    mov word [player_x], 0
    jmp .x_ok

.clamp_x_max:
    mov word [player_x], 288

.x_ok:
    ; Clamp player Y position (keep 32x32 sprite fully on screen)
    mov ax, [player_y]
    cmp ax, 0
    jl .clamp_y_min
    cmp ax, 168             ; 200 - 32 = 168
    jg .clamp_y_max
    jmp .y_ok

.clamp_y_min:
    mov word [player_y], 0
    jmp .y_ok

.clamp_y_max:
    mov word [player_y], 168

.y_ok:
.not_running:
    pop rbx
    pop rax
    pop rbp
    ret

; Render current game state
game_render:
    push rbp
    mov rbp, rsp
    push rax
    push rbx
    push rcx
    push rdx

    ; Check if game is running
    cmp byte [game_state], GAME_STATE_RUNNING
    jne .not_running

    ; Clear screen to dark blue background
    mov rdi, 1              ; Dark blue color
    call vga_clear_screen

    ; Draw player sprite at (player_x, player_y)
    mov rdi, [player_sprite]
    movzx rsi, word [player_x]
    movzx rdx, word [player_y]
    call sprite_blit

    ; Draw a simple border around the player for visibility
    ; Top pixel
    movzx rdi, word [player_x]
    movzx rsi, word [player_y]
    dec rsi
    mov rdx, 14             ; Yellow color
    call vga_plot_pixel

    ; Bottom pixel
    movzx rdi, word [player_x]
    movzx rsi, word [player_y]
    inc rsi
    mov rdx, 14
    call vga_plot_pixel

    ; Left pixel
    movzx rdi, word [player_x]
    dec rdi
    movzx rsi, word [player_y]
    mov rdx, 14
    call vga_plot_pixel

    ; Right pixel
    movzx rdi, word [player_x]
    inc rdi
    movzx rsi, word [player_y]
    mov rdx, 14
    call vga_plot_pixel

    ; Flip buffer to display (double buffering)
    call vga_flip_buffer

.not_running:
    pop rdx
    pop rcx
    pop rbx
    pop rax
    pop rbp
    ret

; Check if game is currently running
; Returns: RAX = 1 if running, 0 if not
game_is_running:
    push rbp
    mov rbp, rsp

    ; Return current game state (1 = running, 0 = stopped/paused)
    movzx rax, byte [game_state]
    cmp rax, GAME_STATE_RUNNING
    je .is_running

    mov rax, 0              ; Not running
    jmp .exit

.is_running:
    mov rax, 1              ; Running

.exit:
    pop rbp
    ret

; Shutdown game systems
game_shutdown:
    push rbp
    mov rbp, rsp

    ; Set game state to stopped
    mov byte [game_state], GAME_STATE_STOPPED

    ; Clear screen
    mov rdi, 0              ; Black
    call vga_clear_screen
    call vga_flip_buffer

    ; Reset initialization flag
    mov byte [game_initialized], 0

    ; Development: signal QEMU to exit if isa-debug-exit is present
    ; Matches Makefile: -device isa-debug-exit,iobase=0x501,iosize=0x01
    mov dx, 0x501
    mov al, 0x2A
    out dx, al

    pop rbp
    ret

; Handle player input and controls
game_handle_input:
    push rbp
    mov rbp, rsp
    push rax
    push rbx

    ; Drain a few scancodes and handle immediate make codes (responsive input)
    mov ecx, 16                 ; process up to 16 scancodes per frame
.sc_loop:
    call keyboard_get_scancode
    test rax, rax
    jz .after_sc_loop
    ; Ignore break codes (bit7 set)
    test al, 0x80
    jnz .next_sc
    ; Handle make codes for WASD and ESC
    ; Log scancode
    mov rdi, log_sc
    call serial_write_str
    call serial_write_hex8      ; AL still holds scancode
    call serial_crlf
    cmp al, 0x11                ; W
    jne .sc_check_s
    mov rdi, log_w
    call serial_write_str
    call serial_crlf
    mov ax, [player_y]
    movzx bx, byte [movement_speed]
    sub ax, bx
    mov [player_y], ax
    jmp .next_sc
.sc_check_s:
    cmp al, 0x1F                ; S
    jne .sc_check_a
    mov rdi, log_s
    call serial_write_str
    call serial_crlf
    mov ax, [player_y]
    movzx bx, byte [movement_speed]
    add ax, bx
    mov [player_y], ax
    jmp .next_sc
.sc_check_a:
    cmp al, 0x1E                ; A
    jne .sc_check_d
    mov rdi, log_a
    call serial_write_str
    call serial_crlf
    mov ax, [player_x]
    movzx bx, byte [movement_speed]
    sub ax, bx
    mov [player_x], ax
    jmp .next_sc
.sc_check_d:
    cmp al, 0x20                ; D
    jne .sc_check_esc
    mov rdi, log_d
    call serial_write_str
    call serial_crlf
    mov ax, [player_x]
    movzx bx, byte [movement_speed]
    add ax, bx
    mov [player_x], ax
    jmp .next_sc
.sc_check_esc:
    cmp al, 0x01                ; ESC
    jne .next_sc
    mov rdi, log_esc
    call serial_write_str
    call serial_crlf
    call game_shutdown
    jmp .input_done
.next_sc:
    dec ecx
    jnz .sc_loop
.after_sc_loop:

    ; Also support held-state checks for smooth movement
    ; Check for movement keys (WASD)

    ; Check W key (move up)
    mov rdi, 0x11           ; W key scancode
    call keyboard_is_key_pressed
    test rax, rax
    jz .check_s

    ; Move player up
    mov ax, [player_y]
    movzx bx, byte [movement_speed]
    sub ax, bx
    mov [player_y], ax

.check_s:
    ; Check S key (move down)
    mov rdi, 0x1F           ; S key scancode
    call keyboard_is_key_pressed
    test rax, rax
    jz .check_a

    ; Move player down
    mov ax, [player_y]
    movzx bx, byte [movement_speed]
    add ax, bx
    mov [player_y], ax

.check_a:
    ; Check A key (move left)
    mov rdi, 0x1E           ; A key scancode
    call keyboard_is_key_pressed
    test rax, rax
    jz .check_d

    ; Move player left
    mov ax, [player_x]
    movzx bx, byte [movement_speed]
    sub ax, bx
    mov [player_x], ax

.check_d:
    ; Check D key (move right)
    mov rdi, 0x20           ; D key scancode
    call keyboard_is_key_pressed
    test rax, rax
    jz .check_esc

    ; Move player right
    mov ax, [player_x]
    movzx bx, byte [movement_speed]
    add ax, bx
    mov [player_x], ax

.check_esc:
    ; Check ESC key (quit game)
    mov rdi, 0x01           ; ESC key scancode
    call keyboard_is_key_pressed
    test rax, rax
    jz .input_done

    ; Quit game
    call game_shutdown

.input_done:
    pop rbx
    pop rax
    pop rbp
    ret

; Main game loop (for bootloader integration)
; This is the entry point that runs the complete game
game_main_loop:
    push rbp
    mov rbp, rsp

    ; Initialize game
    call game_init
    test rax, rax
    jz .init_failed

.game_loop:
    ; Check if still running
    call game_is_running
    test rax, rax
    jnz .running
    mov rdi, log_not_running
    call serial_write_str
    call serial_crlf
    jmp .game_loop_end
.running:

    ; Update game logic
    call game_update

    ; Render frame
    call game_render

    ; TODO: Add frame rate limiting here
    ; For now, just continue immediately

    jmp .game_loop

.game_loop_end:
    ; Clean shutdown
    call game_shutdown
    jmp .exit

.init_failed:
    ; Initialization failed - halt system
    ; In bootloader, this might display an error message

.exit:
    pop rbp
    ret