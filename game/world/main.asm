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
    movement_speed          db 2        ; Pixels per movement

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
    extern vga_init
    extern vga_set_mode
    extern vga_plot_pixel
    extern vga_clear_screen
    extern vga_flip_buffer

; Initialize game systems
; Returns: RAX = 1 if successful, 0 if failed
game_init:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx

    ; Check if already initialized
    cmp byte [game_initialized], 1
    je .already_initialized

    ; Initialize VGA graphics system
    call vga_init
    test rax, rax
    jz .init_failed

    ; Set graphics mode (320x200x256)
    mov rdi, 0x13
    call vga_set_mode
    test rax, rax
    jz .init_failed

    ; Initialize keyboard system
    call keyboard_init
    test rax, rax
    jz .init_failed

    ; Clear screen to black
    mov rdi, 0              ; Black color
    call vga_clear_screen

    ; Initialize player at center of screen
    mov word [player_x], 160
    mov word [player_y], 100
    mov byte [player_color], 15     ; White

    ; Reset frame counter
    mov qword [frame_counter], 0

    ; Mark as initialized and running
    mov byte [game_initialized], 1
    mov byte [game_state], GAME_STATE_RUNNING

.already_initialized:
    mov rax, 1              ; Success
    jmp .exit

.init_failed:
    mov rax, 0              ; Failure

.exit:
    pop rcx
    pop rbx
    pop rbp
    ret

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

    ; Clamp player X position
    mov ax, [player_x]
    cmp ax, 0
    jl .clamp_x_min
    cmp ax, 319             ; Screen width - 1
    jg .clamp_x_max
    jmp .x_ok

.clamp_x_min:
    mov word [player_x], 0
    jmp .x_ok

.clamp_x_max:
    mov word [player_x], 319

.x_ok:
    ; Clamp player Y position
    mov ax, [player_y]
    cmp ax, 0
    jl .clamp_y_min
    cmp ax, 199             ; Screen height - 1
    jg .clamp_y_max
    jmp .y_ok

.clamp_y_min:
    mov word [player_y], 0
    jmp .y_ok

.clamp_y_max:
    mov word [player_y], 199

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

    ; Draw player as a simple pixel
    movzx rdi, word [player_x]      ; X coordinate
    movzx rsi, word [player_y]      ; Y coordinate
    movzx rdx, byte [player_color]  ; Color
    call vga_plot_pixel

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

    pop rbp
    ret

; Handle player input and controls
game_handle_input:
    push rbp
    mov rbp, rsp
    push rax
    push rbx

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
    jz .game_loop_end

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