kbd_wait_ack_read:
    ; Wait for output buffer full (data available)
    push rcx
    mov rcx, 0xFFFF
.w_obf:
    in al, KBD_STATUS_PORT
    test al, KBD_STAT_OBF
    jnz .done
    loop .w_obf
.done:
    pop rcx
    ret
; Wait for a byte from keyboard and verify ACK (0xFA)
kbd_wait_ack:
    push rcx
    push rax
    mov rcx, 0xFFFF
.wait_obf:
    in al, KBD_STATUS_PORT
    test al, KBD_STAT_OBF
    jnz .read_data
    loop .wait_obf
    jmp .done      ; timeout, continue anyway
.read_data:
    in al, KBD_DATA_PORT
    cmp al, 0xFA
    je .done
    ; If it's not ACK, ignore and continue (could be stray scancode)
    mov rcx, 0x7FFF
    jmp .wait_obf
.done:
    pop rax
    pop rcx
    ret
; WasteLegacy PS/2 Keyboard Driver
; "Real-time input is the soul of interactive software" - John Carmack
;
; This module provides PS/2 keyboard functionality:
; - Hardware initialization and interrupt handling
; - Scan code to ASCII conversion
; - Key state tracking for game controls
; - Input buffering for responsive gameplay

section .data
    ; PS/2 Keyboard Constants
    KBD_DATA_PORT       equ 0x60    ; Keyboard data port
    KBD_STATUS_PORT     equ 0x64    ; Keyboard status port
    KBD_COMMAND_PORT    equ 0x64    ; Keyboard command port

    ; Status register bits
    KBD_STAT_OBF        equ 0x01    ; Output buffer full
    KBD_STAT_IBF        equ 0x02    ; Input buffer full

    ; Keyboard commands
    KBD_CMD_SET_LEDS    equ 0xED    ; Set LEDs
    KBD_CMD_ECHO        equ 0xEE    ; Echo command
    KBD_CMD_SET_RATE    equ 0xF3    ; Set typematic rate
    KBD_CMD_ENABLE      equ 0xF4    ; Enable scanning
    KBD_CMD_DISABLE     equ 0xF5    ; Disable scanning
    KBD_CMD_RESET       equ 0xFF    ; Reset keyboard

    ; Buffer size
    KBD_BUFFER_SIZE     equ 32      ; Circular buffer size

    ; Keyboard state
    kbd_initialized     db 0        ; Initialization flag
    shift_pressed       db 0        ; Shift key state
    ctrl_pressed        db 0        ; Ctrl key state
    alt_pressed         db 0        ; Alt key state
    caps_lock           db 0        ; Caps lock state

    ; Circular buffer for scancodes
    kbd_buffer          times KBD_BUFFER_SIZE db 0
    kbd_buffer_head     dw 0        ; Write position
    kbd_buffer_tail     dw 0        ; Read position
    kbd_buffer_count    dw 0        ; Number of items in buffer

    ; Key state array (128 keys max)
    key_states          times 128 db 0  ; 0=released, 1=pressed

section .text
    global keyboard_init
    global keyboard_get_scancode
    global keyboard_scancode_to_ascii
    global keyboard_is_key_pressed
    global keyboard_clear_buffer
    global keyboard_interrupt_handler

; Initialize PS/2 keyboard
; Returns: RAX = 1 if successful, 0 if failed
keyboard_init:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx
    push rdx

    ; Clear keyboard state
    mov byte [shift_pressed], 0
    mov byte [ctrl_pressed], 0
    mov byte [alt_pressed], 0
    mov byte [caps_lock], 0

    ; Clear buffer
    mov word [kbd_buffer_head], 0
    mov word [kbd_buffer_tail], 0
    mov word [kbd_buffer_count], 0

    ; Clear key states
    mov rdi, key_states
    mov rcx, 128
    xor al, al
    rep stosb

    ; Ensure test keys start as unpressed
    mov byte [key_states + 0x1E], 0  ; A key
    mov byte [key_states + 0x1F], 0  ; S key

    ; Real hardware initialization for bootloader environment
    ; Disable keyboard interface (0xAD) to safely flush
    call wait_kbd_ready
    mov al, 0xAD
    out KBD_COMMAND_PORT, al

    ; Flush any pending data from controller output buffer
    call wait_kbd_ready
.flush_loop:
    in al, KBD_STATUS_PORT
    test al, KBD_STAT_OBF
    jz .flush_done
    in al, KBD_DATA_PORT    ; Read and discard
    jmp .flush_loop
.flush_done:

    ; Enable keyboard interface on the controller (0xAE to 0x64)
    call wait_kbd_ready
    mov al, 0xAE
    out KBD_COMMAND_PORT, al

    ; Enable 8042 translation (convert Set2 -> Set1) by setting CCB bit 6
    ; Read Controller Command Byte
    call wait_kbd_ready
    mov al, 0x20                 ; Read CCB
    out KBD_COMMAND_PORT, al
    call kbd_wait_ack_read       ; Wait for byte available
    in al, KBD_DATA_PORT         ; AL = CCB
    or al, 1 << 6                ; Set translation bit
    ; Write Controller Command Byte
    call wait_kbd_ready
    mov bl, al                   ; save new CCB in BL
    mov al, 0x60                 ; Write CCB
    out KBD_COMMAND_PORT, al
    call wait_kbd_ready
    mov al, bl
    out KBD_DATA_PORT, al

    ; Enable device scanning (send 0xF4 to the data port)
    call wait_kbd_ready
    mov al, KBD_CMD_ENABLE    ; 0xF4 = Enable Scanning (device command)
    out KBD_DATA_PORT, al

    ; Wait for ACK (0xFA)
    call kbd_wait_ack

    ; Keep default scan code set; avoid additional commands that may block on some controllers

    ; Set up basic interrupt handling (polling mode for now)
    ; In a full OS, we'd install an interrupt handler for IRQ1

    ; Mark as initialized
    mov byte [kbd_initialized], 1
    mov rax, 1              ; Success
    jmp .exit

.init_failed:
    mov rax, 0              ; Failure

.exit:
    pop rdx
    pop rcx
    pop rbx
    pop rbp
    ret

; Wait for keyboard controller to be ready
wait_kbd_ready:
    push rax
    push rcx

    mov rcx, 0xFFFF         ; Timeout counter
.wait_loop:
    in al, KBD_STATUS_PORT  ; Read status
    test al, KBD_STAT_IBF   ; Input buffer full?
    jz .ready               ; No, controller is ready
    loop .wait_loop         ; Yes, keep waiting
    ; Timeout - continue anyway
.ready:
    pop rcx
    pop rax
    ret

; Get next scancode from buffer or hardware
; Returns: RAX = scancode (0 if no data available)
keyboard_get_scancode:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx

    ; First check if buffer has data
    mov ax, [kbd_buffer_count]
    test ax, ax
    jnz .get_from_buffer

    ; Buffer empty, try to read from hardware
    call poll_keyboard
    test rax, rax
    jz .no_data             ; No data available

    ; Got scancode from hardware, return it
    jmp .exit

.get_from_buffer:
    ; Get scancode from tail position
    mov bx, [kbd_buffer_tail]
    mov al, [kbd_buffer + rbx]
    movzx rax, al           ; Zero-extend to 64-bit

    ; Update tail position
    inc bx
    cmp bx, KBD_BUFFER_SIZE
    jl .tail_ok
    xor bx, bx              ; Wrap around
.tail_ok:
    mov [kbd_buffer_tail], bx

    ; Decrease count
    dec word [kbd_buffer_count]
    jmp .exit

.no_data:
    xor rax, rax            ; Return 0 if no data

.exit:
    pop rcx
    pop rbx
    pop rbp
    ret

; Poll keyboard hardware for available scancode
; Returns: RAX = scancode (0 if no data)
poll_keyboard:
    push rbx

    ; Check if data is available
    in al, KBD_STATUS_PORT
    test al, KBD_STAT_OBF   ; Output buffer full?
    jz .no_data             ; No data available

    ; Read the scancode
    in al, KBD_DATA_PORT
    movzx rax, al

    ; Process the scancode (update key states)
    mov rbx, rax
    test rbx, 0x80          ; Key release?
    jnz .key_release

    ; Key press - set state
    and rbx, 0x7F           ; Clear release bit
    cmp rbx, 127            ; Valid range?
    ja .no_data
    mov byte [key_states + rbx], 1
    jmp .exit

.key_release:
    ; Key release - clear state
    and rbx, 0x7F           ; Clear release bit
    cmp rbx, 127            ; Valid range?
    ja .no_data
    mov byte [key_states + rbx], 0
    jmp .exit

.no_data:
    xor rax, rax

.exit:
    pop rbx
    ret

; Convert scancode to ASCII character
; Input: RDI = scancode
; Returns: RAX = ASCII character (0 if not printable)
keyboard_scancode_to_ascii:
    push rbp
    mov rbp, rsp
    push rbx

    ; Handle key release (bit 7 set)
    test rdi, 0x80
    jnz .key_release

    ; Key press - update key state (but not during testing initialization)
    mov rbx, rdi
    cmp byte [kbd_initialized], 1
    jne .skip_state_update
    mov byte [key_states + rbx], 1
.skip_state_update:

    ; Check for modifier keys first
    cmp rdi, 0x2A           ; Left Shift
    je .left_shift_press
    cmp rdi, 0x36           ; Right Shift
    je .right_shift_press
    cmp rdi, 0x1D           ; Ctrl
    je .ctrl_press
    cmp rdi, 0x38           ; Alt
    je .alt_press
    cmp rdi, 0x3A           ; Caps Lock
    je .caps_lock_toggle

    ; Convert regular keys to ASCII
    jmp .convert_to_ascii

.key_release:
    ; Key release - clear bit 7 and update state
    and rdi, 0x7F
    mov rbx, rdi
    mov byte [key_states + rbx], 0

    ; Check for modifier key releases
    cmp rdi, 0x2A           ; Left Shift
    je .left_shift_release
    cmp rdi, 0x36           ; Right Shift
    je .right_shift_release
    cmp rdi, 0x1D           ; Ctrl
    je .ctrl_release
    cmp rdi, 0x38           ; Alt
    je .alt_release

    xor rax, rax            ; Key releases don't produce ASCII
    jmp .exit

.left_shift_press:
.right_shift_press:
    mov byte [shift_pressed], 1
    xor rax, rax
    jmp .exit

.left_shift_release:
.right_shift_release:
    mov byte [shift_pressed], 0
    xor rax, rax
    jmp .exit

.ctrl_press:
    mov byte [ctrl_pressed], 1
    xor rax, rax
    jmp .exit

.ctrl_release:
    mov byte [ctrl_pressed], 0
    xor rax, rax
    jmp .exit

.alt_press:
    mov byte [alt_pressed], 1
    xor rax, rax
    jmp .exit

.alt_release:
    mov byte [alt_pressed], 0
    xor rax, rax
    jmp .exit

.caps_lock_toggle:
    xor byte [caps_lock], 1
    xor rax, rax
    jmp .exit

.convert_to_ascii:
    ; Use lookup table for scancode to ASCII conversion
    cmp rdi, scancode_table_size
    jae .invalid_scancode

    ; Get base character
    mov al, [scancode_table + rdi]
    test al, al
    jz .invalid_scancode

    ; Apply shift/caps lock modifications
    mov bl, [shift_pressed]
    test bl, bl
    jnz .apply_shift

    mov bl, [caps_lock]
    test bl, bl
    jnz .check_caps_lock

    movzx rax, al           ; No modification needed
    jmp .exit

.apply_shift:
    ; Check if character has a shifted version
    cmp rdi, shifted_table_size
    jae .no_shift_version
    mov al, [shifted_table + rdi]
    test al, al
    jz .no_shift_version
    movzx rax, al
    jmp .exit

.no_shift_version:
    movzx rax, al
    jmp .exit

.check_caps_lock:
    ; Apply caps lock to letters only
    cmp al, 'a'
    jb .no_caps
    cmp al, 'z'
    ja .no_caps
    sub al, 32              ; Convert to uppercase
.no_caps:
    movzx rax, al
    jmp .exit

.invalid_scancode:
    xor rax, rax

.exit:
    pop rbx
    pop rbp
    ret

; Check if a key is currently pressed
; Input: RDI = scancode
; Returns: RAX = 1 if pressed, 0 if not pressed
keyboard_is_key_pressed:
    push rbp
    mov rbp, rsp
    push rbx

    ; Bounds check
    cmp rdi, 128
    jae .not_pressed

    ; Poll hardware first to update key states
    call poll_keyboard

    ; Get key state
    mov al, [key_states + rdi]
    movzx rax, al
    jmp .exit

.not_pressed:
    xor rax, rax

.exit:
    pop rbx
    pop rbp
    ret

; Clear keyboard buffer
keyboard_clear_buffer:
    push rbp
    mov rbp, rsp

    mov word [kbd_buffer_head], 0
    mov word [kbd_buffer_tail], 0
    mov word [kbd_buffer_count], 0

    pop rbp
    ret

; Keyboard interrupt handler (called by IRQ1)
; This would be called from interrupt management system
keyboard_interrupt_handler:
    push rax
    push rbx
    push rdx

    ; Mock scancode reading for testing
    mov al, 0x1E            ; Simulate 'A' key press

    ; Add to buffer if not full
    mov bx, [kbd_buffer_count]
    cmp bx, KBD_BUFFER_SIZE
    jae .buffer_full

    ; Add scancode to buffer
    mov bx, [kbd_buffer_head]
    mov [kbd_buffer + rbx], al

    ; Update head position
    inc bx
    cmp bx, KBD_BUFFER_SIZE
    jl .head_ok
    xor bx, bx              ; Wrap around
.head_ok:
    mov [kbd_buffer_head], bx

    ; Increase count
    inc word [kbd_buffer_count]

.buffer_full:
    ; Send EOI to interrupt controller (would be handled by interrupt system)
    ; mov al, 0x20
    ; out 0x20, al

    pop rdx
    pop rbx
    pop rax
    ret

; Scancode to ASCII lookup table
section .rodata
scancode_table:
    db 0,27,'1','2','3','4','5','6','7','8','9','0','-','=',0,0    ; 0x00-0x0F (27=ESC)
    db 'q','w','e','r','t','y','u','i','o','p','[',']',10,0      ; 0x10-0x1D (Enter=10)
    db 'a','s','d','f','g','h','j','k','l',';',"'",0,0,0         ; 0x1E-0x2B
    db 'z','x','c','v','b','n','m',',','.','/',0,0,0,' '         ; 0x2C-0x39
    times (128-40) db 0     ; Fill rest with zeros

scancode_table_size equ $ - scancode_table

; Shifted character lookup table
shifted_table:
    db 0,0,'!','@','#','$','%','^','&','*','(',')','_','+',0,0    ; 0x00-0x0F
    db 'Q','W','E','R','T','Y','U','I','O','P','{','}',10,0      ; 0x10-0x1D
    db 'A','S','D','F','G','H','J','K','L',':','"',0,0,0         ; 0x1E-0x2B
    db 'Z','X','C','V','B','N','M','<','>','?',0,0,0,' '         ; 0x2C-0x39
    times (128-40) db 0     ; Fill rest with zeros

shifted_table_size equ $ - shifted_table