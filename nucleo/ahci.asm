; ============================================================
; MailOS - AHCI mínimo (SATA, 1 setor) - fallback seguro
; Não ativa se não houver controlador/porta compatível.
; ============================================================

AHCI_CLASS             equ 0x01
AHCI_SUBCLASS          equ 0x06

ahci_presente:         db 0
ahci_porta:            db 0
ahci_mmio:             dq 0
ahci_port_mmio:        dq 0
ahci_cmdlist:          dq 0
ahci_fis:              dq 0
ahci_cmdtable:         dq 0
ahci_identify_buf:     times 512 db 0

ahci_inicializar:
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
    push r13

    cmp byte [ahci_presente], 1
    je .ok

    xor r12d, r12d              ; índice dispositivo PCI
    mov r13d, [hw_pci_dispositivos]
.find:
    cmp r12d, r13d
    jae .fail
    mov eax, r12d
    imul eax, HW_TAM_DISPOSITIVO
    lea rdi, [hw_tabela_dispositivos + rax]
    cmp byte [rdi + 3], 1
    jne .next
    cmp byte [rdi + 8], AHCI_CLASS
    jne .next
    cmp byte [rdi + 9], AHCI_SUBCLASS
    jne .next

    movzx ebx, byte [rdi + 0]   ; bus
    movzx ecx, byte [rdi + 1]   ; dev
    movzx edx, byte [rdi + 2]   ; func
    mov esi, 0x24               ; BAR5
    call pci_make_addr
    call pci_cfg_read32
    and eax, 0xFFFFFFF0
    mov [ahci_mmio], rax
    jmp .got
.next:
    inc r12d
    jmp .find

.got:
    mov rax, [ahci_mmio]
    cmp eax, 0
    je .fail
    cmp eax, 0xFFFFFFF0
    je .fail
    and rax, 0xFFFFFFFFFFFF0000
    mov [ahci_mmio], rax
    call memoria_mapear_2mb_identidade
    mov rax, [ahci_mmio]
    add rax, 0x00200000
    call memoria_mapear_2mb_identidade

    mov rsi, [ahci_mmio]
    mov eax, [rsi + 0x00]       ; CAP
    cmp eax, 0
    je .fail
    cmp eax, 0xFFFFFFFF
    je .fail

    ; GHC.AE = 1
    mov eax, [rsi + 0x04]
    or eax, (1 << 31)
    mov [rsi + 0x04], eax

    mov ebx, [rsi + 0x0C]       ; PI
    cmp ebx, 0
    je .fail

    xor ecx, ecx
.port_loop:
    cmp ecx, 32
    jae .fail
    bt ebx, ecx
    jnc .port_next
    mov r9d, ecx
    shl r9d, 7
    add r9d, 0x100
    mov r10, [ahci_mmio]
    add r10, r9
    mov eax, [r10 + 0x28]       ; SSTS
    and eax, 0x0F
    cmp eax, 3
    jne .port_next
    mov eax, [r10 + 0x24]       ; SIG
    cmp eax, 0xEB140101         ; ATAPI
    je .port_next
    ; aceitar SATA disk
    mov [ahci_porta], cl
    mov [ahci_port_mmio], r10
    jmp .port_ok
.port_next:
    inc ecx
    jmp .port_loop

.port_ok:
    mov r10, [ahci_port_mmio]
    ; stop CMD.ST/FRE
    mov eax, [r10 + 0x18]
    and eax, ~((1<<0) | (1<<4))
    mov [r10 + 0x18], eax
    mov ecx, 100000
.wait_stop:
    mov eax, [r10 + 0x18]
    test eax, ((1<<15)|(1<<14)) ; CR|FR
    jz .stopped
    pause
    dec ecx
    jnz .wait_stop
    jmp .fail
.stopped:

    mov rcx, 4096
    call memoria_alocar
    cmp rax, 0
    je .fail
    add rax, 1023
    and rax, 0xFFFFFFFFFFFFFC00
    mov [ahci_cmdlist], rax
    mov rdi, rax
    mov rcx, 1024/8
    xor rax, rax
    rep stosq

    mov rcx, 4096
    call memoria_alocar
    cmp rax, 0
    je .fail
    add rax, 255
    and rax, 0xFFFFFFFFFFFFFF00
    mov [ahci_fis], rax
    mov rdi, rax
    mov rcx, 256/8
    xor rax, rax
    rep stosq

    mov rcx, 4096
    call memoria_alocar
    cmp rax, 0
    je .fail
    add rax, 255
    and rax, 0xFFFFFFFFFFFFFF00
    mov [ahci_cmdtable], rax
    mov rdi, rax
    mov rcx, 512/8
    xor rax, rax
    rep stosq

    mov r10, [ahci_port_mmio]
    mov rax, [ahci_cmdlist]
    mov [r10 + 0x00], eax
    shr rax, 32
    mov [r10 + 0x04], eax
    mov rax, [ahci_fis]
    mov [r10 + 0x08], eax
    shr rax, 32
    mov [r10 + 0x0C], eax

    mov dword [r10 + 0x10], 0xFFFFFFFF
    mov dword [r10 + 0x30], 0xFFFFFFFF
    ; IE off (polling)
    mov dword [r10 + 0x14], 0

    mov eax, [r10 + 0x18]
    or eax, (1<<4)|(1<<0)
    mov [r10 + 0x18], eax

    mov byte [ahci_presente], 1
.ok:
    clc
    jmp .out
.fail:
    mov byte [ahci_presente], 0
    stc
.out:
    pop r13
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
    ret

; ------------------------------------------------------------
; ahci_ler_setor
; EAX=LBA, RDI=buffer 512
; ------------------------------------------------------------
ahci_ler_setor:
    mov rsi, rdi
    mov edx, eax
    mov eax, 0x25               ; READ DMA EXT
    mov ecx, 1
    jmp ahci_comando_setor

ahci_escrever_setor:
    mov edx, eax
    mov eax, 0x35               ; WRITE DMA EXT
    mov ecx, 1
    jmp ahci_comando_setor

; ------------------------------------------------------------
; ahci_comando_setor
; EAX=ATA cmd, EDX=LBA, ECX=count, RSI=buffer
; ------------------------------------------------------------
ahci_comando_setor:
    push rbx
    push rcx
    push rdx
    push rdi
    push r8
    push r9
    push r10
    push r11

    cmp byte [ahci_presente], 1
    jne .fail

    mov r8d, eax    ; cmd
    mov r9d, edx    ; lba
    mov r10d, ecx   ; count
    mov r11, rsi    ; buffer

    mov rdi, [ahci_cmdtable]
    mov rcx, 256/8
    xor rax, rax
    rep stosq

    ; CFIS
    mov rdi, [ahci_cmdtable]
    mov byte [rdi + 0], 0x27    ; FIS REG H2D
    mov byte [rdi + 1], 0x80    ; C
    mov al, r8b
    mov [rdi + 2], al           ; command
    mov byte [rdi + 3], 0
    mov eax, r9d
    mov [rdi + 4], al           ; LBA0
    shr eax, 8
    mov [rdi + 5], al           ; LBA1
    shr eax, 8
    mov [rdi + 6], al           ; LBA2
    mov byte [rdi + 7], 0x40    ; LBA mode
    mov eax, r9d
    shr eax, 24
    mov [rdi + 8], al           ; LBA3
    mov byte [rdi + 9], 0       ; LBA4
    mov byte [rdi + 10], 0      ; LBA5
    mov byte [rdi + 11], 0
    mov eax, r10d
    mov [rdi + 12], al          ; count low
    mov byte [rdi + 13], 0
    mov byte [rdi + 14], 0
    mov byte [rdi + 15], 0

    ; PRDT entry 0
    mov rax, r11
    mov [rdi + 0x80], eax
    shr rax, 32
    mov [rdi + 0x84], eax
    mov dword [rdi + 0x88], 0
    mov eax, r10d
    shl eax, 9
    dec eax
    mov [rdi + 0x8C], eax       ; DBC (bytes-1)

    ; command header slot 0
    mov rdi, [ahci_cmdlist]
    mov eax, 5                  ; CFL=5 dwords
    cmp r8b, 0x35               ; WRITE DMA EXT
    jne .no_write
    or eax, (1 << 6)            ; W
.no_write:
    mov word [rdi + 0], ax
    mov word [rdi + 2], 1       ; PRDTL = 1
    mov dword [rdi + 4], 0      ; PRDBC
    mov rax, [ahci_cmdtable]
    mov [rdi + 8], eax
    shr rax, 32
    mov [rdi + 12], eax

    mov r10, [ahci_port_mmio]
    ; clear IS
    mov dword [r10 + 0x30], 0xFFFFFFFF
    ; issue slot 0
    mov dword [r10 + 0x38], 1

    mov rcx, 1000000
.wait:
    mov eax, [r10 + 0x38]
    test eax, 1
    jz .done
    mov eax, [r10 + 0x30]
    test eax, (1<<30)           ; TFES
    jnz .fail
    pause
    dec rcx
    jnz .wait
    jmp .fail
.done:
    mov eax, [r10 + 0x30]
    test eax, (1<<30)
    jnz .fail
    clc
    jmp .out
.fail:
    stc
.out:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    ret
