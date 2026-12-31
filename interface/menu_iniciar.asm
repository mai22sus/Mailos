; ============================================================
; MailOS - Interface gráfica
; Menu Iniciar (estilo clássico Windows 95)
; ============================================================

MENU_INICIAR_LARGURA equ 180
MENU_INICIAR_ALTURA  equ 250
MENU_INICIAR_COR_FUNDO equ 0x00C0C0C0
MENU_INICIAR_COR_CLARA equ 0x00FFFFFF
MENU_INICIAR_COR_ESCURO equ 0x00808080
MENU_INICIAR_COR_PRETO equ 0x00000000
MENU_INICIAR_FAIXA_LARGURA equ 28
MENU_INICIAR_FAIXA_COR equ 0x00808080

menu_iniciar_aberto: db 0
menu_iniciar_pad:    db 0, 0, 0

; ------------------------------------------------------------
; menu_iniciar_obter_posicao
; Saída:
;   EAX = x
;   EBX = y
;   ECX = largura
;   EDX = altura
; Posicionado imediatamente acima da barra de tarefas,
; alinhado à esquerda do botão Iniciar.
; ------------------------------------------------------------
menu_iniciar_obter_posicao:
    ; x alinhado à esquerda do botão Iniciar
    mov eax, INICIAR_BOTAO_X

    ; y = topo da barra de tarefas - altura do menu
    mov ebx, [fb_info + 16]
    sub ebx, BARRA_TAREFAS_ALTURA
    sub ebx, MENU_INICIAR_ALTURA

    mov ecx, MENU_INICIAR_LARGURA
    mov edx, MENU_INICIAR_ALTURA
    ret

; ------------------------------------------------------------
; menu_iniciar_desenhar
; Desenha o menu Iniciar (vazio) na posição correta.
; ------------------------------------------------------------
menu_iniciar_desenhar:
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

    cmp byte [fb_info + 27], 0
    je .fim

    call menu_iniciar_obter_posicao
    mov r8d, eax    ; x
    mov r9d, ebx    ; y
    mov r10d, ecx   ; largura
    mov r11d, edx   ; altura

    ; Fundo cinza-claro
    mov edi, MENU_INICIAR_COR_FUNDO
    mov eax, r9d
    mov ebx, r11d
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo

    ; Borda 3D (relevo): topo/esquerda claros, baixo/direita escuros
    ; Topo branco (2px)
    mov edi, MENU_INICIAR_COR_CLARA
    mov eax, r9d
    mov ebx, 1
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, MENU_INICIAR_COR_CLARA
    mov eax, r9d
    add eax, 1
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 1
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo

    ; Esquerda branca (2px)
    mov edi, MENU_INICIAR_COR_CLARA
    mov eax, r9d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, MENU_INICIAR_COR_CLARA
    mov eax, r9d
    add eax, 1
    mov ebx, r11d
    sub ebx, 2
    mov ecx, 1
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo

    ; Base preta (externa)
    mov edi, MENU_INICIAR_COR_PRETO
    mov eax, r9d
    add eax, r11d
    sub eax, 1
    mov ebx, 1
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    ; Base cinza escuro (interna)
    mov edi, MENU_INICIAR_COR_ESCURO
    mov eax, r9d
    add eax, r11d
    sub eax, 2
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo

    ; Direita preta (externa)
    mov edi, MENU_INICIAR_COR_PRETO
    mov eax, r9d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 1
    call barra_tarefas_preencher_retangulo
    ; Direita cinza escuro (interna)
    mov edi, MENU_INICIAR_COR_ESCURO
    mov eax, r9d
    add eax, 1
    mov ebx, r11d
    sub ebx, 2
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 2
    call barra_tarefas_preencher_retangulo

    ; Faixa vertical esquerda (cinza-escuro), dentro das bordas internas
    mov edi, MENU_INICIAR_FAIXA_COR
    mov eax, r9d
    add eax, 2                  ; abaixo borda superior interna
    mov ebx, r11d
    sub ebx, 4                  ; respeita bordas superior/inferior internas
    mov ecx, MENU_INICIAR_FAIXA_LARGURA
    mov edx, r8d
    add edx, 2                  ; após borda esquerda interna
    call barra_tarefas_preencher_retangulo

    ; Texto vertical "MailOS Beta" (baixo->cima)
    mov edi, r8d
    add edi, 2                  ; x faixa
    mov esi, r9d
    add esi, 2                  ; y topo interno
    mov ecx, r11d
    sub ecx, 4                  ; altura interna
    mov edx, MENU_INICIAR_FAIXA_LARGURA
    call fonte_vertical_desenhar_texto_menu

    ; Linha separadora acima do item "Desligar..."
    mov edi, MENU_INICIAR_COR_ESCURO
    mov eax, r9d
    add eax, r11d
    sub eax, 40
    mov ebx, 1
    mov ecx, r10d
    sub ecx, MENU_INICIAR_FAIXA_LARGURA + 8
    mov edx, r8d
    add edx, MENU_INICIAR_FAIXA_LARGURA + 6
    call barra_tarefas_preencher_retangulo
    mov edi, MENU_INICIAR_COR_CLARA
    mov eax, r9d
    add eax, r11d
    sub eax, 39
    mov ebx, 1
    mov ecx, r10d
    sub ecx, MENU_INICIAR_FAIXA_LARGURA + 8
    mov edx, r8d
    add edx, MENU_INICIAR_FAIXA_LARGURA + 6
    call barra_tarefas_preencher_retangulo

    ; Ícone pequeno (desligar)
    mov edi, r8d
    add edi, MENU_INICIAR_FAIXA_LARGURA + 10
    mov eax, r9d
    add eax, r11d
    sub eax, 34
    mov esi, eax
    call menu_iniciar_desenhar_icone_desligar

    ; Texto "Desligar..."
    lea rsi, [rel menu_iniciar_texto_desligar]
    mov edx, menu_iniciar_texto_desligar_fim - menu_iniciar_texto_desligar
    mov edi, r8d
    add edi, MENU_INICIAR_FAIXA_LARGURA + 36
    mov eax, r9d
    add eax, r11d
    sub eax, 30
    mov r9d, eax
    mov ebx, MENU_INICIAR_COR_PRETO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string

.fim:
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
; menu_iniciar_abrir
; ------------------------------------------------------------
menu_iniciar_abrir:
    push rax
    push rbx
    cmp byte [menu_iniciar_aberto], 1
    je .fim
    mov byte [menu_iniciar_aberto], 1
    call cursor_ocultar
    call menu_iniciar_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.fim:
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; menu_iniciar_fechar
; Redesenha o fundo da interface na área do menu e a barra.
; ------------------------------------------------------------
menu_iniciar_fechar:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push r8
    push r9
    push r10
    push r11

    cmp byte [menu_iniciar_aberto], 0
    je .fim
    mov byte [menu_iniciar_aberto], 0

    call menu_iniciar_obter_posicao
    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx

    call cursor_ocultar

    ; Limpar área do menu com a cor de fundo da interface
    mov edi, COR_FUNDO_INTERFACE
    mov eax, r9d
    mov ebx, r11d
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo

    ; Redesenhar barra de tarefas, botão e relógio (para garantir integridade)
    call barra_tarefas_desenhar
    call iniciar_botao_desenhar
    ; Redesenhar relógio forçado
    mov byte [relogio_ultima_hora], 0xFF
    mov byte [relogio_ultimo_minuto], 0xFF
    call relogio_atualizar

    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao

.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; menu_iniciar_ponto_dentro
; Entrada: EAX=x, EBX=y
; Saída: AL=1 se dentro, AL=0 se fora
; ------------------------------------------------------------
menu_iniciar_ponto_dentro:
    push rbx
    push rcx
    push rdx
    push r8
    push r9
    push r10
    push r11

    mov r8d, eax
    mov r9d, ebx
    call menu_iniciar_obter_posicao
    mov r10d, eax
    mov r11d, ebx

    cmp r8d, r10d
    jb .nao
    mov eax, r10d
    add eax, ecx
    cmp r8d, eax
    jae .nao

    cmp r9d, r11d
    jb .nao
    mov eax, r11d
    add eax, edx
    cmp r9d, eax
    jae .nao

    mov al, 1
    jmp .fim
.nao:
    xor al, al
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; menu_iniciar_item_desligar_hit
; Entrada: EAX=x, EBX=y
; Saída: AL=1 se dentro do item "Desligar..."
; ------------------------------------------------------------
menu_iniciar_item_desligar_hit:
    push rbx
    push rcx
    push rdx
    push r8
    push r9
    push r10
    push r11

    mov r8d, eax
    mov r9d, ebx
    call menu_iniciar_obter_posicao
    ; eax=x, ebx=y, ecx=larg, edx=alt
    mov r10d, eax
    mov r11d, ebx

    ; item: x = menu_x + faixa + 4, w = largura - faixa - 8
    ; y = menu_y + alt - 36, h = 28
    mov eax, r10d
    add eax, MENU_INICIAR_FAIXA_LARGURA + 4
    mov ebx, r11d
    add ebx, edx
    sub ebx, 36
    mov ecx, ecx
    sub ecx, MENU_INICIAR_FAIXA_LARGURA + 8
    mov edx, 28

    cmp r8d, eax
    jb .nao
    mov r10d, eax
    add r10d, ecx
    cmp r8d, r10d
    jae .nao
    cmp r9d, ebx
    jb .nao
    mov r10d, ebx
    add r10d, edx
    cmp r9d, r10d
    jae .nao
    mov al, 1
    jmp .fim
.nao:
    xor al, al
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; menu_iniciar_desenhar_icone_desligar
; Entrada: EDI=x, ESI=y (topo do ícone 16x16)
; Ícone simples estilo computador/energia (Win95-like)
; ------------------------------------------------------------
menu_iniciar_desenhar_icone_desligar:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push rsi
    push r8
    push r9

    mov r8d, edi
    mov r9d, esi

    ; monitor (caixa azul)
    mov edi, 0x00000080
    mov eax, r9d
    add eax, 1
    mov ebx, 10
    mov ecx, 14
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo

    ; moldura clara
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 1
    mov ebx, 1
    mov ecx, 14
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 1
    mov ebx, 10
    mov ecx, 1
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo

    ; moldura escura
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 10
    mov ebx, 1
    mov ecx, 14
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 1
    mov ebx, 10
    mov ecx, 1
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo

    ; base do monitor
    mov edi, 0x00C0C0C0
    mov eax, r9d
    add eax, 12
    mov ebx, 2
    mov ecx, 8
    mov edx, r8d
    add edx, 4
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00808080
    mov eax, r9d
    add eax, 14
    mov ebx, 1
    mov ecx, 12
    mov edx, r8d
    add edx, 2
    call barra_tarefas_preencher_retangulo

    ; "botão power" vermelho pequeno
    mov edi, 0x00FF0000
    mov eax, r9d
    add eax, 4
    mov ebx, 3
    mov ecx, 3
    mov edx, r8d
    add edx, 10
    call barra_tarefas_preencher_retangulo

    pop r9
    pop r8
    pop rsi
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

menu_iniciar_texto_desligar: db 'Desligar...'
menu_iniciar_texto_desligar_fim:
