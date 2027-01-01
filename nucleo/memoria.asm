; ============================================================
; Módulo de memória (básico)
; Gerenciamento simples de memória física por blocos (bump allocator)
; e informações de mapa de memória para o núcleo.
; ============================================================

INICIO_MEMORIA_LIVRE equ 0x00300000   ; após kernel e terminal
FIM_MEMORIA_LIVRE    equ 0x00F00000   ; limite simples (15 MB) fallback
TAMANHO_PAGINA       equ 4096

proximo_endereco_livre: dq INICIO_MEMORIA_LIVRE
total_alocado:          dq 0
memoria_limite_superior: dq FIM_MEMORIA_LIVRE

memoria_inicializar:
    push rax
    push rbx
    mov qword [proximo_endereco_livre], INICIO_MEMORIA_LIVRE
    mov qword [total_alocado], 0
    mov qword [memoria_limite_superior], FIM_MEMORIA_LIVRE

    ; Se E820 detectou memória utilizável, usar topo (limitado a área segura baixa)
    mov rax, [hw_memoria_usable_kb]
    cmp rax, 0
    je .fim
    ; converter KB -> bytes
    shl rax, 10
    ; manter dentro de limites seguros do mapeamento atual (máx 64MB para evitar tocar MMIO alto não mapeado)
    mov rbx, 0x04000000
    cmp rax, rbx
    jbe .usa
    mov rax, rbx
.usa:
    ; mínimo 16MB
    cmp rax, 0x01000000
    jb .fim
    mov [memoria_limite_superior], rax
.fim:
    pop rbx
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

    cmp rbx, [memoria_limite_superior]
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
    cmp rbx, [memoria_limite_superior]
    ja .falha
    mov [proximo_endereco_livre], rbx
    add qword [total_alocado], TAMANHO_PAGINA
    pop rbx
    ret
.falha:
    xor rax, rax
    pop rbx
    ret

; ------------------------------------------------------------
; memoria_mapear_2mb_identidade
; Entrada: RAX = endereço físico (será alinhado em 2MB)
; Saída: CF=0 ok
; Mapeia identidade 2MB no espaço atual (primeiros 4GB).
; ------------------------------------------------------------
memoria_mapear_2mb_identidade:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    mov rbx, rax
    and rbx, 0xFFFFFFFFFFE00000 ; alinhar 2MB

    ; pdpt_idx = (addr >> 30) & 3
    mov rcx, rbx
    shr rcx, 30
    and rcx, 3

    ; pd_idx = (addr >> 21) & 511
    mov rdx, rbx
    shr rdx, 21
    and rdx, 511

    ; PD base = 0x3000 + pdpt_idx*0x1000
    mov rsi, rcx
    shl rsi, 12
    add rsi, 0x00003000

    ; entry addr = PD + pd_idx*8
    mov rdi, rdx
    shl rdi, 3
    add rdi, rsi

    ; entry = phys | present|rw|ps (0x87)
    mov rax, rbx
    or rax, 0x0000000000000087
    mov [rdi], rax

    ; invlpg não é necessário para identidade simples; recarregar CR3
    mov rax, cr3
    mov cr3, rax

    clc
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
