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
