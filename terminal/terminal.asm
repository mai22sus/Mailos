; ============================================================
; MailOS Beta v0.1 compilação 0.2.2026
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
SYS_EXECUTAR_INTERFACE equ 7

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

    ; Verificar comando "mailos"
    mov rsi, buffer_entrada
    mov rdi, comando_mailos
    call comparar_string
    cmp rax, 1
    jne .nao_mailos

    mov rax, SYS_EXECUTAR_INTERFACE
    int 0x80
    ; se retornou, houve erro ao carregar/executar interface
    mov rbx, mensagem_erro_interface
    mov rcx, mensagem_erro_interface_fim - mensagem_erro_interface
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    jmp loop_principal

.nao_mailos:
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
; comparar_string
; Entrada: RSI = string A (terminada em 0), RDI = string B (terminada em 0)
; Saída: RAX = 1 se iguais, 0 se diferentes
; ------------------------------------------------------------
comparar_string:
    push rbx
    push rcx
    push rsi
    push rdi
.loop:
    mov al, [rsi]
    mov bl, [rdi]
    cmp al, bl
    jne .dif
    cmp al, 0
    je .igual
    inc rsi
    inc rdi
    jmp .loop
.igual:
    mov rax, 1
    jmp .fim
.dif:
    xor rax, rax
.fim:
    pop rdi
    pop rsi
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; Dados
; ------------------------------------------------------------
mensagem_boas_vindas:
    db '========================================', 10
    db ' MailOS Beta v0.1 compilacao 0.2.2026', 10
    db ' Terminal independente (modo usuario)', 10
    db '========================================', 10
    db 'digite "mailos" para iniciar o sistema', 10, 10
mensagem_boas_vindas_fim:

mensagem_prompt: db 'mailos> '
mensagem_prompt_fim:

mensagem_comando_nao_encontrado: db 'Comando nao encontrado: '
mensagem_comando_nao_encontrado_fim:

mensagem_comando_nao_encontrado_sufixo: db 10
mensagem_comando_nao_encontrado_sufixo_fim:

comando_mailos: db 'mailos', 0

mensagem_erro_interface: db 'Erro: nao foi possivel abrir a interface.', 10
mensagem_erro_interface_fim:

buffer_entrada: times TAMANHO_BUFFER_ENTRADA db 0
