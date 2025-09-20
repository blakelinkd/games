; Simple COM1 Serial Debug Output (QEMU -serial stdio)
; Provides: serial_init, serial_write_byte, serial_write_str, serial_write_hex8, serial_crlf

section .data
    COM1_BASE       equ 0x3F8
    COM1_THR        equ COM1_BASE + 0   ; Transmit Holding Register (write)
    COM1_RBR        equ COM1_BASE + 0   ; Receiver Buffer Register (read)
    COM1_IER        equ COM1_BASE + 1
    COM1_LCR        equ COM1_BASE + 3
    COM1_MCR        equ COM1_BASE + 4
    COM1_LSR        equ COM1_BASE + 5
    COM1_DLL        equ COM1_BASE + 0   ; Divisor Latch Low (when DLAB=1)
    COM1_DLM        equ COM1_BASE + 1   ; Divisor Latch High (when DLAB=1)

section .text
    global serial_init
    global serial_write_byte
    global serial_write_str
    global serial_write_hex8
    global serial_crlf

; Initialize COM1 to 115200 8N1
serial_init:
    push rax
    push rdx

    ; Disable interrupts
    mov dx, COM1_IER
    xor al, al
    out dx, al

    ; Enable DLAB to set baud divisor
    mov dx, COM1_LCR
    mov al, 0x80
    out dx, al

    ; Set divisor to 1 (115200 baud)
    mov dx, COM1_DLL
    mov al, 0x01
    out dx, al
    mov dx, COM1_DLM
    xor al, al
    out dx, al

    ; 8 bits, no parity, one stop bit (clear DLAB)
    mov dx, COM1_LCR
    mov al, 0x03
    out dx, al

    ; Modem Control: DTR, RTS set
    mov dx, COM1_MCR
    mov al, 0x03
    out dx, al

    pop rdx
    pop rax
    ret

; Wait until THR empty (LSR bit 5)
serial_wait_thr_empty:
    push rdx
    mov dx, COM1_LSR
.check:
    in al, dx
    test al, 0x20
    jz .check
    pop rdx
    ret

; Write one byte in AL
serial_write_byte:
    push rax
    call serial_wait_thr_empty
    mov dx, COM1_THR
    pop rax
    out dx, al
    ret

; Write CRLF
serial_crlf:
    push rax
    mov al, 0x0D
    call serial_write_byte
    mov al, 0x0A
    call serial_write_byte
    pop rax
    ret

; Write zero-terminated string at RDI
serial_write_str:
    push rax
    push rdi
.next:
    mov al, [rdi]
    test al, al
    jz .done
    call serial_write_byte
    inc rdi
    jmp .next
.done:
    pop rdi
    pop rax
    ret

; Write 8-bit value in AL as two hex chars
serial_write_hex8:
    push rax
    push rbx
    mov bl, al
    ; high nibble
    mov al, bl
    shr al, 4
    call hex_nibble
    ; low nibble
    mov al, bl
    and al, 0x0F
    call hex_nibble
    pop rbx
    pop rax
    ret

; convert 0..15 in AL to hex and write
hex_nibble:
    add al, '0'
    cmp al, '9'
    jle .emit
    add al, 7   ; 'A' - '9' - 1
.emit:
    jmp serial_write_byte
