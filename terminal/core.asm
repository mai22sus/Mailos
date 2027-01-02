; ============================================================
; MailOS - Core compartilhado do Terminal
; Usado pelo terminal em modo texto e pela janela Terminal na interface.
; O ambiente deve fornecer rotinas de I/O:
;   terminal_io_escrever_texto (RBX=ptr, RCX=tam)
;   terminal_io_escrever_caractere (BL=char)
;   terminal_io_ler_tecla -> AL
;   terminal_io_executar_interface
;   terminal_io_executar_instalador
;   terminal_io_desligar
;   terminal_io_reiniciar
;   terminal_io_obter_origem_boot -> AL
; E pode definir:
;   %define TERMINAL_JANELA 1   (desabilita comando mailos)
; ============================================================

TAMANHO_BUFFER_ENTRADA equ 128
TAMANHO_BUFFER_ARQ     equ 1024

terminal_inicializar:
    push rax
    push rbx
    push rcx
    call terminal_io_obter_origem_boot
    mov [origem_boot_disco], al

    mov rbx, mensagem_boas_vindas
    mov rcx, mensagem_boas_vindas_fim - mensagem_boas_vindas
    call terminal_io_escrever_texto
    pop rcx
    pop rbx
    pop rax
    ret

terminal_imprimir_prompt:
    push rbx
    push rcx
    mov rbx, mensagem_prompt
    mov rcx, mensagem_prompt_fim - mensagem_prompt
    call terminal_io_escrever_texto
    pop rcx
    pop rbx
    ret

; Processa o terminal em loop (modo texto bloqueante)
terminal_loop_principal:
    call terminal_imprimir_prompt

    ; Ler linha
    mov rdi, buffer_entrada
    xor rcx, rcx

.ler_caractere:
    call terminal_io_ler_tecla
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
    call terminal_io_escrever_caractere
    jmp .ler_caractere

.backspace:
    cmp rcx, 0
    je .ler_caractere
    dec rcx
    mov bl, 8
    call terminal_io_escrever_caractere
    jmp .ler_caractere

.enter:
    mov byte [rdi + rcx], 0
    mov bl, 10
    call terminal_io_escrever_caractere
    cmp rcx, 0
    je terminal_loop_principal
    call terminal_processar_linha
    jmp terminal_loop_principal

; ------------------------------------------------------------
; terminal_processar_linha
; Processa comando em buffer_entrada (terminado em 0)
; ------------------------------------------------------------
terminal_processar_linha:

%ifndef TERMINAL_JANELA
    ; mailos (somente terminal texto)
    mov rsi, buffer_entrada
    mov rdi, comando_mailos
    call comparar_string
    cmp rax, 1
    jne .tenta_instalar
    call terminal_io_executar_interface
    mov rbx, mensagem_erro_interface
    mov rcx, mensagem_erro_interface_fim - mensagem_erro_interface
    call terminal_io_escrever_texto
    ret
%else
    ; no terminal em janela, "mailos" nao existe
    jmp .tenta_instalar
%endif

.tenta_instalar:
    mov rsi, buffer_entrada
    mov rdi, comando_instalar
    call comparar_string
    cmp rax, 1
    jne .tenta_ajuda
    cmp byte [origem_boot_disco], 1
    je .desconhecido
    call terminal_io_executar_instalador
%ifndef TERMINAL_JANELA
    mov rbx, mensagem_erro_instalador
    mov rcx, mensagem_erro_instalador_fim - mensagem_erro_instalador
    call terminal_io_escrever_texto
%endif
    ret

.tenta_ajuda:
    mov rsi, buffer_entrada
    mov rdi, comando_ajuda
    call comparar_string
    cmp rax, 1
    jne .tenta_desligar
    cmp byte [origem_boot_disco], 1
    je .ajuda_disco
%ifndef TERMINAL_JANELA
    mov rbx, msg_ajuda_principal
    mov rcx, msg_ajuda_principal_fim - msg_ajuda_principal
%else
    mov rbx, msg_ajuda_principal_janela
    mov rcx, msg_ajuda_principal_janela_fim - msg_ajuda_principal_janela
%endif
    call terminal_io_escrever_texto
    ret
.ajuda_disco:
%ifndef TERMINAL_JANELA
    mov rbx, msg_ajuda_principal_disco
    mov rcx, msg_ajuda_principal_disco_fim - msg_ajuda_principal_disco
%else
    mov rbx, msg_ajuda_principal_disco_janela
    mov rcx, msg_ajuda_principal_disco_janela_fim - msg_ajuda_principal_disco_janela
%endif
    call terminal_io_escrever_texto
    ret

.tenta_desligar:
    mov rsi, buffer_entrada
    mov rdi, comando_desligar
    call comparar_string
    cmp rax, 1
    jne .tenta_reiniciar
    mov rbx, msg_desligando
    mov rcx, msg_desligando_fim - msg_desligando
    call terminal_io_escrever_texto
    call terminal_io_desligar
    ret

.tenta_reiniciar:
    mov rsi, buffer_entrada
    mov rdi, comando_reiniciar
    call comparar_string
    cmp rax, 1
    jne .desconhecido
    mov rbx, msg_reiniciando
    mov rcx, msg_reiniciando_fim - msg_reiniciando
    call terminal_io_escrever_texto
    call terminal_io_reiniciar
    ret


.desconhecido:
    mov rbx, mensagem_comando_nao_encontrado
    mov rcx, mensagem_comando_nao_encontrado_fim - mensagem_comando_nao_encontrado
    call terminal_io_escrever_texto
    mov rbx, buffer_entrada
    mov rsi, buffer_entrada
    xor rcx, rcx
.conta:
    cmp byte [rsi + rcx], 0
    je .conta_fim
    inc rcx
    jmp .conta
.conta_fim:
    call terminal_io_escrever_texto
    mov rbx, mensagem_nl
    mov rcx, 1
    call terminal_io_escrever_texto
    ret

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
; Dados compartilhados
; ------------------------------------------------------------
mensagem_boas_vindas:
    db '========================================', 10
    db ' MailOS Beta v0.3 compilacao 0.15.2027', 10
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

msg_ajuda_principal_disco:
    db 'Comandos disponiveis:', 10
    db '  ajuda      - mostra esta ajuda', 10
    db '  mailos     - abre a interface grafica', 10
    db '  desligar   - desliga o computador', 10
    db '  reiniciar  - reinicia o computador', 10
msg_ajuda_principal_disco_fim:

msg_ajuda_principal_janela:
    db 'Comandos disponiveis:', 10
    db '  ajuda      - mostra esta ajuda', 10
    db '  instalar   - abre o instalador do MailOS', 10
    db '  desligar   - desliga o computador', 10
    db '  reiniciar  - reinicia o computador', 10
msg_ajuda_principal_janela_fim:

msg_ajuda_principal_disco_janela:
    db 'Comandos disponiveis:', 10
    db '  ajuda      - mostra esta ajuda', 10
    db '  desligar   - desliga o computador', 10
    db '  reiniciar  - reinicia o computador', 10
msg_ajuda_principal_disco_janela_fim:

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

origem_boot_disco: db 0
alinha_core: db 0,0,0,0,0,0,0

buffer_entrada: times TAMANHO_BUFFER_ENTRADA db 0
buffer_arquivo: times TAMANHO_BUFFER_ARQ db 0
