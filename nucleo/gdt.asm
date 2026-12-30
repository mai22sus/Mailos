; ============================================================
; Módulo GDT/TSS do núcleo
; Define segmentos de núcleo e usuário e TSS para transição de anel.
; ============================================================

; Seletores
SELETOR_CODIGO_NUCLEO equ 0x08
SELETOR_DADOS_NUCLEO  equ 0x10
SELETOR_CODIGO_USUARIO equ 0x1B   ; 0x18 | RPL 3
SELETOR_DADOS_USUARIO  equ 0x23   ; 0x20 | RPL 3
SELETOR_TSS            equ 0x28

align 8
gdt_nucleo:
    dq 0x0000000000000000          ; 0x00 nulo
    dq 0x00AF9A000000FFFF          ; 0x08 código núcleo (64-bit)
    dq 0x00AF92000000FFFF          ; 0x10 dados núcleo
    dq 0x00AFFA000000FFFF          ; 0x18 código usuário (64-bit, DPL=3)
    dq 0x00AFF2000000FFFF          ; 0x20 dados usuário (DPL=3)
gdt_tss_descrito:
    dq 0                            ; 0x28 TSS baixo
    dq 0                            ; 0x30 TSS alto
gdt_nucleo_fim:

gdt_nucleo_descritor:
    dw gdt_nucleo_fim - gdt_nucleo - 1
    dq gdt_nucleo

PILHA_NUCLEO_RSP0_VALOR equ 0x0009F000

align 16
tss_estrutura:
    dd 0                ; reservado
    dq PILHA_NUCLEO_RSP0_VALOR ; RSP0
    dq 0                ; RSP1
    dq 0                ; RSP2
    dq 0                ; reservado
    dq 0                ; IST1
    dq 0                ; IST2
    dq 0                ; IST3
    dq 0                ; IST4
    dq 0                ; IST5
    dq 0                ; IST6
    dq 0                ; IST7
    dq 0                ; reservado
    dw 0                ; reservado
    dw tss_fim - tss_estrutura ; IOPB offset
tss_fim:

gdt_inicializar:
    push rax
    push rbx
    push rcx
    push rdx

    ; Configurar descritor TSS na GDT
    mov rax, tss_estrutura
    mov rbx, tss_fim - tss_estrutura - 1  ; limite

    ; base bits 0-15
    mov word [gdt_tss_descrito + 2], ax
    ; base bits 16-23
    shr rax, 16
    mov byte [gdt_tss_descrito + 4], al
    ; tipo (0x9 = TSS disponível 64-bit) + P=1 + DPL=0 => 0x89
    mov byte [gdt_tss_descrito + 5], 0x89
    ; limite 0-15 e flags (limite bits 16-19 = 0)
    mov word [gdt_tss_descrito + 0], bx
    mov byte [gdt_tss_descrito + 6], 0
    ; base bits 24-31
    shr rax, 8
    mov byte [gdt_tss_descrito + 7], al
    ; base bits 32-63
    shr rax, 8
    mov dword [gdt_tss_descrito + 8], eax
    mov dword [gdt_tss_descrito + 12], 0

    ; Carregar GDT
    lgdt [gdt_nucleo_descritor]

    ; Recarregar segmentos de dados
    mov ax, SELETOR_DADOS_NUCLEO
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov fs, ax
    mov gs, ax

    ; Recarregar CS com far return
    push qword SELETOR_CODIGO_NUCLEO
    lea rax, [rel .recarregado]
    push rax
    retfq
.recarregado:

    ; Carregar TSS
    mov ax, SELETOR_TSS
    ltr ax

    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
