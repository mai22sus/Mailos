; ============================================================
; Módulo de memória (básico)
; Gerenciamento simples de memória física por blocos (bump allocator)
; e informações de mapa de memória para o núcleo.
; ============================================================

INICIO_MEMORIA_LIVRE equ 0x00300000   ; após kernel e terminal
FIM_MEMORIA_LIVRE    equ 0x00F00000   ; limite simples (15 MB)
TAMANHO_PAGINA       equ 4096

proximo_endereco_livre: dq INICIO_MEMORIA_LIVRE
total_alocado:          dq 0

memoria_inicializar:
    push rax
    mov qword [proximo_endereco_livre], INICIO_MEMORIA_LIVRE
    mov qword [total_alocado], 0
    pop rax
    ret

; ------------------------------------------------------------
; memoria_alocar
; Entrada: RCX = tamanho em bytes
; Saída: RAX = endereço alocado (ou 0 se falha)
; ------------------------------------------------------------
memoria_alocar:
    push rbx
    push rdx

    mov rax, [proximo_endereco_livre]
    mov rbx, rax
    add rbx, rcx
    ; alinhar para 16 bytes
    add rbx, 15
    and rbx, 0xFFFFFFFFFFFFFFF0

    cmp rbx, FIM_MEMORIA_LIVRE
    ja .falha

    mov [proximo_endereco_livre], rbx
    sub rbx, rax
    add [total_alocado], rbx
    ; RAX já tem endereço de retorno
    pop rdx
    pop rbx
    ret

.falha:
    xor rax, rax
    pop rdx
    pop rbx
    ret

; ------------------------------------------------------------
; memoria_alocar_pagina
; Saída: RAX = endereço da página (4KB alinhada) ou 0
; ------------------------------------------------------------
memoria_alocar_pagina:
    push rbx
    mov rax, [proximo_endereco_livre]
    add rax, 0xFFF
    and rax, 0xFFFFFFFFFFFFF000
    mov rbx, rax
    add rbx, TAMANHO_PAGINA
    cmp rbx, FIM_MEMORIA_LIVRE
    ja .falha
    mov [proximo_endereco_livre], rbx
    add qword [total_alocado], TAMANHO_PAGINA
    pop rbx
    ret
.falha:
    xor rax, rax
    pop rbx
    ret
