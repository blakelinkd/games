; WasteLegacy Memory Manager
; "Memory is a precious resource. Treat it with respect." - John Carmack
;
; This module provides heap allocation for our game engine.
; Design goals:
; - Fast allocation/deallocation
; - Minimal fragmentation
; - Predictable performance
; - Small memory overhead

section .data
    ; Memory heap constants
    HEAP_START      equ 0x300000    ; Start at 3MB (avoid kernel at 1MB)
    HEAP_SIZE       equ 0x200000    ; 2MB heap size
    BLOCK_HEADER    equ 8           ; 8 bytes per block header
    MIN_BLOCK_SIZE  equ 16          ; Minimum block size (power of 2)

    ; Heap metadata
    heap_base       dq HEAP_START   ; Base address of heap
    heap_end        dq HEAP_START + HEAP_SIZE
    heap_free       dq 0            ; Free space remaining
    heap_blocks     dq 0            ; Number of allocated blocks

    ; Simple free list (linked list of free blocks)
    free_list_head  dq 0            ; Pointer to first free block

section .text
    global memory_init
    global memory_alloc
    global memory_free
    global memory_get_stats

; Initialize memory management system
; No parameters
; Returns: nothing
memory_init:
    push rbp
    mov rbp, rsp

    ; Set up initial heap state
    mov rax, HEAP_START
    mov [heap_base], rax

    mov rax, HEAP_SIZE
    mov [heap_free], rax

    mov qword [heap_blocks], 0

    ; Create initial free block covering entire heap
    mov rdi, HEAP_START         ; Block address
    mov rax, HEAP_SIZE - BLOCK_HEADER  ; Available size
    mov [rdi], rax              ; Size field
    mov qword [rdi + 8], 0      ; Next pointer (null)
    mov [free_list_head], rdi   ; Head of free list

    pop rbp
    ret

; Allocate memory block
; Input: RDI = size in bytes
; Returns: RAX = pointer to allocated memory (0 if failed)
memory_alloc:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx
    push rdx

    ; Align size to 8-byte boundary
    add rdi, 7
    and rdi, ~7

    ; Minimum allocation size
    cmp rdi, MIN_BLOCK_SIZE
    jae .size_ok
    mov rdi, MIN_BLOCK_SIZE
.size_ok:

    ; Search free list for suitable block
    mov rbx, [free_list_head]   ; Current block
    mov rcx, 0                  ; Previous block

.search_loop:
    test rbx, rbx               ; Check if we've reached end of list
    jz .no_block_found

    mov rax, [rbx]              ; Get block size
    cmp rax, rdi                ; Is block large enough?
    jae .block_found

    ; Move to next block
    mov rcx, rbx                ; Previous = current
    mov rbx, [rbx + 8]          ; Current = current->next
    jmp .search_loop

.block_found:
    ; Found suitable block
    ; Check if we should split the block
    mov rdx, [rbx]              ; Block size
    sub rdx, rdi                ; Remaining size after allocation
    cmp rdx, MIN_BLOCK_SIZE + BLOCK_HEADER
    jb .use_entire_block

    ; Split the block
    mov rax, rbx                ; Save allocated block address
    add rax, BLOCK_HEADER       ; Skip header for return value

    ; Set up allocated block header
    mov [rbx], rdi              ; Size of allocated block

    ; Create new free block from remainder
    mov rdx, rbx
    add rdx, rdi
    add rdx, BLOCK_HEADER       ; Address of new free block

    mov rcx, [rbx]              ; Original block size
    sub rcx, rdi
    sub rcx, BLOCK_HEADER       ; Size of remaining block
    mov [rdx], rcx              ; Set size of new free block

    mov rcx, [rbx + 8]          ; Original next pointer
    mov [rdx + 8], rcx          ; New block points to original next

    ; Update free list to point to new free block
    test rcx, rcx               ; Was this the first block?
    jnz .update_previous
    mov [free_list_head], rdx   ; Update head
    jmp .allocation_done

.update_previous:
    ; Update previous block's next pointer
    mov [rcx + 8], rdx
    jmp .allocation_done

.use_entire_block:
    ; Use entire block without splitting
    mov rax, rbx
    add rax, BLOCK_HEADER       ; Skip header for return value

    ; Remove block from free list
    mov rdx, [rbx + 8]          ; Next block
    test rcx, rcx               ; Is there a previous block?
    jz .update_head
    mov [rcx + 8], rdx          ; Previous->next = current->next
    jmp .allocation_done

.update_head:
    mov [free_list_head], rdx   ; Update head

.allocation_done:
    ; Update statistics
    inc qword [heap_blocks]
    sub qword [heap_free], rdi
    add qword [heap_free], BLOCK_HEADER  ; Account for header overhead

    jmp .exit

.no_block_found:
    ; No suitable block found
    xor rax, rax                ; Return NULL

.exit:
    pop rdx
    pop rcx
    pop rbx
    pop rbp
    ret

; Free memory block
; Input: RDI = pointer to memory to free
; Returns: nothing
memory_free:
    push rbp
    mov rbp, rsp
    push rbx
    push rcx
    push rdx

    ; Validate pointer
    test rdi, rdi
    jz .exit                    ; Ignore NULL pointers

    ; Get block header address
    sub rdi, BLOCK_HEADER

    ; Validate block is within heap
    mov rax, [heap_base]
    cmp rdi, rax
    jb .exit                    ; Below heap

    mov rax, [heap_end]
    cmp rdi, rax
    jae .exit                   ; Above heap

    ; Get block size
    mov rbx, [rdi]              ; Block size

    ; Simple insertion at head of free list (TODO: implement coalescing)
    mov rax, [free_list_head]
    mov [rdi + 8], rax          ; Block->next = old_head
    mov [free_list_head], rdi   ; head = block

    ; Update statistics
    dec qword [heap_blocks]
    add qword [heap_free], rbx

.exit:
    pop rdx
    pop rcx
    pop rbx
    pop rbp
    ret

; Get memory statistics
; Input: RDI = pointer to stats structure
; Returns: nothing
; Stats structure:
;   offset 0: total heap size (8 bytes)
;   offset 8: free bytes (8 bytes)
;   offset 16: allocated blocks count (8 bytes)
memory_get_stats:
    push rbp
    mov rbp, rsp

    ; Fill stats structure
    mov rax, HEAP_SIZE
    mov [rdi], rax              ; Total size

    mov rax, [heap_free]
    mov [rdi + 8], rax          ; Free bytes

    mov rax, [heap_blocks]
    mov [rdi + 16], rax         ; Block count

    pop rbp
    ret