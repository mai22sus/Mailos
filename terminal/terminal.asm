; ============================================================
; MailOS Beta v0.2 compilação 0.8.2026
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
SYS_EXECUTAR_INSTALADOR equ 28
SYS_USA_LISTAR         equ 16
SYS_USA_LER            equ 17
SYS_USA_ESCREVER       equ 18
SYS_USA_CRIAR          equ 19
SYS_USA_MKDIR          equ 20
SYS_USA_REMOVER        equ 21
SYS_USA_COPIAR         equ 22
SYS_USA_INFO           equ 23
SYS_USA_ISO_LISTAR     equ 26
SYS_USA_ISO_LER        equ 27
SYS_DESLIGAR           equ 34
SYS_REINICIAR          equ 35

TAMANHO_BUFFER_ENTRADA equ 128
TAMANHO_BUFFER_ARQ     equ 1024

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
    xor rcx, rcx

.ler_caractere:
    mov rax, SYS_LER_TECLA
    int 0x80
    cmp al, 10
    je .enter
    cmp al, 13
    je .enter
    cmp al, 8
    je .backspace
    cmp rcx, TAMANHO_BUFFER_ENTRADA - 1
    jae .ler_caractere
    mov [rdi + rcx], al
    inc rcx
    movzx rbx, al
    mov rax, SYS_ESCREVER_CARACTERE
    int 0x80
    jmp .ler_caractere

.backspace:
    cmp rcx, 0
    je .ler_caractere
    dec rcx
    mov rbx, 8
    mov rax, SYS_ESCREVER_CARACTERE
    int 0x80
    jmp .ler_caractere

.enter:
    mov byte [rdi + rcx], 0
    mov rbx, 10
    mov rax, SYS_ESCREVER_CARACTERE
    int 0x80
    cmp rcx, 0
    je loop_principal

    ; mailos
    mov rsi, buffer_entrada
    mov rdi, comando_mailos
    call comparar_string
    cmp rax, 1
    jne .tenta_instalar
    mov rax, SYS_EXECUTAR_INTERFACE
    int 0x80
    mov rbx, mensagem_erro_interface
    mov rcx, mensagem_erro_interface_fim - mensagem_erro_interface
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    jmp loop_principal

.tenta_instalar:
    mov rsi, buffer_entrada
    mov rdi, comando_instalar
    call comparar_string
    cmp rax, 1
    jne .tenta_ajuda
    mov rax, SYS_EXECUTAR_INSTALADOR
    int 0x80
    mov rbx, mensagem_erro_instalador
    mov rcx, mensagem_erro_instalador_fim - mensagem_erro_instalador
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    jmp loop_principal

.tenta_ajuda:
    mov rsi, buffer_entrada
    mov rdi, comando_ajuda
    call comparar_string
    cmp rax, 1
    jne .tenta_desligar
    mov rbx, msg_ajuda_principal
    mov rcx, msg_ajuda_principal_fim - msg_ajuda_principal
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    jmp loop_principal

.tenta_desligar:
    mov rsi, buffer_entrada
    mov rdi, comando_desligar
    call comparar_string
    cmp rax, 1
    jne .tenta_reiniciar
    mov rbx, msg_desligando
    mov rcx, msg_desligando_fim - msg_desligando
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    mov rax, SYS_DESLIGAR
    int 0x80
    jmp loop_principal

.tenta_reiniciar:
    mov rsi, buffer_entrada
    mov rdi, comando_reiniciar
    call comparar_string
    cmp rax, 1
    jne .desconhecido
    mov rbx, msg_reiniciando
    mov rcx, msg_reiniciando_fim - msg_reiniciando
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    mov rax, SYS_REINICIAR
    int 0x80
    jmp loop_principal

.desconhecido:
    mov rbx, mensagem_comando_nao_encontrado
    mov rcx, mensagem_comando_nao_encontrado_fim - mensagem_comando_nao_encontrado
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    mov rbx, buffer_entrada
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
    mov rbx, mensagem_nl
    mov rcx, 1
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    jmp loop_principal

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
    db ' MailOS Beta v0.2 compilacao 0.8.2026', 10
    db '========================================', 10
    db 'Digite "ajuda" para ver comandos disponiveis.', 10, 10
mensagem_boas_vindas_fim:

mensagem_prompt: db 'mailos> '
mensagem_prompt_fim:


mensagem_comando_nao_encontrado: db 'Comando nao encontrado: '
mensagem_comando_nao_encontrado_fim:
mensagem_nl: db 10

mensagem_erro_interface: db 'Erro: nao foi possivel abrir a interface.', 10
mensagem_erro_interface_fim:

mensagem_erro_instalador: db 'Erro: nao foi possivel abrir o instalador.', 10
mensagem_erro_instalador_fim:

msg_ok: db 'OK', 10
msg_ok_fim:
msg_erro: db 'Erro.', 10
msg_erro_fim:
msg_vazio: db '(vazio)', 10
msg_vazio_fim:
msg_iso_vazio: db '(ISO nao disponivel ou vazia)', 10
msg_iso_vazio_fim:

msg_ajuda_principal:
    db 'Comandos disponiveis:', 10
    db '  ajuda      - mostra esta ajuda', 10
    db '  mailos     - abre a interface grafica', 10
    db '  instalar   - abre o instalador do MailOS', 10
    db '  desligar   - desliga o computador', 10
    db '  reiniciar  - reinicia o computador', 10
msg_ajuda_principal_fim:

msg_desligando: db 'Desligando o MailOS...', 10
msg_desligando_fim:
msg_reiniciando: db 'Reiniciando o MailOS...', 10
msg_reiniciando_fim:


comando_mailos: db 'mailos', 0
comando_instalar: db 'instalar', 0
comando_ajuda: db 'ajuda', 0
comando_desligar: db 'desligar', 0
comando_reiniciar: db 'reiniciar', 0
comando_sair: db 'sair', 0
comando_listar: db 'listar', 0
comando_info: db 'info', 0
comando_listariso: db 'listariso', 0

buffer_entrada: times TAMANHO_BUFFER_ENTRADA db 0
buffer_arquivo: times TAMANHO_BUFFER_ARQ db 0
