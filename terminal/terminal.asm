; ============================================================
; MailOS Beta v0.1 compilação 0.1.2026
; Terminal independente (usuário, ring 3)
; Arquivo: terminal/terminal.asm
; Comunica-se com o núcleo exclusivamente por chamadas de sistema (int 0x80).
; ============================================================

BITS 64
ORG 0x00200000

; Chamadas de sistema (interface documentada)
SYS_ESCREVER_CARACTERE equ 1
SYS_ESCREVER_TEXTO     equ 2
SYS_LER_TECLA          equ 3
SYS_HA_TECLA           equ 4
SYS_LIMPAR_TELA        equ 5
SYS_SAIR               equ 6

TAMANHO_BUFFER_ENTRADA equ 128

inicio_terminal:
    ; Exibir banner
    mov rbx, mensagem_boas_vindas
    mov rcx, mensagem_boas_vindas_fim - mensagem_boas_vindas
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80

loop_principal:
    ; Mostrar prompt
    mov rbx, mensagem_prompt
    mov rcx, mensagem_prompt_fim - mensagem_prompt
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80

    ; Ler linha
    mov rdi, buffer_entrada
    xor rcx, rcx                ; tamanho atual

.ler_caractere:
    mov rax, SYS_LER_TECLA
    int 0x80
    ; AL = caractere

    cmp al, 10
    je .enter
    cmp al, 13
    je .enter
    cmp al, 8
    je .backspace

    ; caractere normal
    cmp rcx, TAMANHO_BUFFER_ENTRADA - 1
    jae .ler_caractere

    mov [rdi + rcx], al
    inc rcx

    ; ecoar caractere
    movzx rbx, al
    mov rax, SYS_ESCREVER_CARACTERE
    int 0x80
    jmp .ler_caractere

.backspace:
    cmp rcx, 0
    je .ler_caractere
    dec rcx
    ; ecoar backspace
    mov rbx, 8
    mov rax, SYS_ESCREVER_CARACTERE
    int 0x80
    jmp .ler_caractere

.enter:
    ; terminar string
    mov byte [rdi + rcx], 0

    ; nova linha
    mov rbx, 10
    mov rax, SYS_ESCREVER_CARACTERE
    int 0x80

    ; se vazio, apenas novo prompt
    cmp rcx, 0
    je loop_principal

    ; Mostrar mensagem de comando não encontrado
    mov rbx, mensagem_comando_nao_encontrado
    mov rcx, mensagem_comando_nao_encontrado_fim - mensagem_comando_nao_encontrado
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80

    ; Mostrar o comando digitado
    mov rbx, buffer_entrada
    ; RCX deve ser tamanho; precisamos do tamanho atual
    ; recalcular tamanho
    mov rsi, buffer_entrada
    xor rcx, rcx
.conta:
    cmp byte [rsi + rcx], 0
    je .conta_fim
    inc rcx
    jmp .conta
.conta_fim:
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80

    mov rbx, mensagem_comando_nao_encontrado_sufixo
    mov rcx, mensagem_comando_nao_encontrado_sufixo_fim - mensagem_comando_nao_encontrado_sufixo
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80

    jmp loop_principal

; ------------------------------------------------------------
; Dados
; ------------------------------------------------------------
mensagem_boas_vindas:
    db '========================================', 10
    db ' MailOS Beta v0.1 compilacao 0.1.2026', 10
    db ' Terminal independente (modo usuario)', 10
    db '========================================', 10
    db 'Digite algo e pressione Enter.', 10, 10
mensagem_boas_vindas_fim:

mensagem_prompt: db 'mailos> '
mensagem_prompt_fim:

mensagem_comando_nao_encontrado: db 'Comando nao encontrado: '
mensagem_comando_nao_encontrado_fim:

mensagem_comando_nao_encontrado_sufixo: db 10
mensagem_comando_nao_encontrado_sufixo_fim:

buffer_entrada: times TAMANHO_BUFFER_ENTRADA db 0
