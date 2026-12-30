; ============================================================
; Módulo de chamadas de sistema
; Interface: int 0x80
; Convenção:
;   RAX = número da chamada
;   RBX, RCX, RDX, RSI, RDI = argumentos
;   Retorno: RAX
; Chamadas:
;   1 = SYS_ESCREVER_CARACTERE  (RBX = caractere)
;   2 = SYS_ESCREVER_TEXTO       (RBX = endereço, RCX = tamanho)
;   3 = SYS_LER_TECLA            (retorna caractere em RAX)
;   4 = SYS_HA_TECLA             (retorna 1 se há tecla, 0 se não)
;   5 = SYS_LIMPAR_TELA
;   6 = SYS_SAIR
; ============================================================

SYS_ESCREVER_CARACTERE equ 1
SYS_ESCREVER_TEXTO     equ 2
SYS_LER_TECLA          equ 3
SYS_HA_TECLA           equ 4
SYS_LIMPAR_TELA        equ 5
SYS_SAIR               equ 6

chamadas_sistema_inicializar:
    ; Nada adicional necessário (IDT já configurada)
    ret

; ------------------------------------------------------------
; Handler int 0x80
; ------------------------------------------------------------
isr_syscall_80:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push rbp
    push r8
    push r9
    push r10
    push r11
    mov r10, rax            ; preservar número da syscall

    mov ax, ds
    push rax
    mov ax, es
    push rax

    mov ax, SELETOR_DADOS_NUCLEO
    mov ds, ax
    mov es, ax

    mov rax, r10            ; restaurar número da syscall

    cmp rax, SYS_ESCREVER_CARACTERE
    je .sys_escrever_caractere
    cmp rax, SYS_ESCREVER_TEXTO
    je .sys_escrever_texto
    cmp rax, SYS_LER_TECLA
    je .sys_ler_tecla
    cmp rax, SYS_HA_TECLA
    je .sys_ha_tecla
    cmp rax, SYS_LIMPAR_TELA
    je .sys_limpar_tela
    cmp rax, SYS_SAIR
    je .sys_sair

    ; chamada desconhecida
    mov rax, 0xFFFFFFFFFFFFFFFF
    jmp .retorno

.sys_escrever_caractere:
    mov al, bl
    call video_escrever_caractere
    xor rax, rax
    jmp .retorno

.sys_escrever_texto:
    ; RBX = endereço, RCX = tamanho
    mov rsi, rbx
    call video_escrever_texto_tamanho
    xor rax, rax
    jmp .retorno

.sys_ler_tecla:
    call teclado_ler_caractere
    movzx rax, al
    jmp .retorno

.sys_ha_tecla:
    call teclado_ha_tecla
    movzx rax, al
    jmp .retorno

.sys_limpar_tela:
    call video_inicializar
    xor rax, rax
    jmp .retorno

.sys_sair:
    ; Finalizar terminal: mostrar mensagem e parar
    mov rsi, mensagem_terminal_finalizado
    call video_escrever_texto
    cli
.parar:
    hlt
    jmp .parar

.retorno:
    mov r11, rax        ; preservar valor de retorno
    pop rax
    mov es, ax
    pop rax
    mov ds, ax
    mov rax, r11        ; restaurar valor de retorno
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbp
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    iretq
