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
MENU_INICIAR_ITEM_ALTURA equ 28
MENU_INICIAR_ITEM_PROGRAMAS_YOFF equ 6
MENU_INICIAR_COR_SELECAO equ 0x00400080
MENU_INICIAR_COR_TEXTO_SELECAO equ 0x00FFFFFF

; Submenu "Programas" (estilo Win95)
MENU_PROGRAMAS_LARGURA equ 170
MENU_PROGRAMAS_ALTURA  equ 60
MENU_PROGRAMAS_ITEM_ALTURA equ 28
MENU_PROGRAMAS_ITEM_YOFF equ 2
MENU_PROGRAMAS_ITEM2_YOFF equ 30

menu_iniciar_aberto: db 0
menu_programas_submenu_aberto: db 0
menu_desligar_hover: db 0
menu_programas_item_hover: db 0
menu_programas_item2_hover: db 0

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

    ; Item "Programas" (abre submenu vazio)
    call menu_iniciar_desenhar_item_programas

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

    ; Item "Desligar..."
    call menu_iniciar_desenhar_item_desligar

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
    mov byte [menu_programas_submenu_aberto], 0
    mov byte [menu_desligar_hover], 0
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

    ; Se submenu Programas estiver aberto, limpar área antes
    cmp byte [menu_programas_submenu_aberto], 0
    je .sem_submenu
    mov byte [menu_programas_submenu_aberto], 0
    call menu_programas_limpar_area
.sem_submenu:

    mov byte [menu_desligar_hover], 0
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

    call desktop_redesenhar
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
; menu_iniciar_item_programas_hit
; Entrada: EAX=x, EBX=y
; Saída: AL=1 se dentro do item "Programas"
; ------------------------------------------------------------
menu_iniciar_item_programas_hit:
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

    ; item Programas: x = menu_x + faixa + 4, w = largura - faixa - 8
    ; y = menu_y + ITEM_PROGRAMAS_YOFF, h = ITEM_ALTURA
    mov eax, r10d
    add eax, MENU_INICIAR_FAIXA_LARGURA + 4
    mov ebx, r11d
    add ebx, MENU_INICIAR_ITEM_PROGRAMAS_YOFF
    mov ecx, ecx
    sub ecx, MENU_INICIAR_FAIXA_LARGURA + 8
    mov edx, MENU_INICIAR_ITEM_ALTURA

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
; menu_programas_obter_posicao
; Saída: EAX=x, EBX=y, ECX=largura, EDX=altura
; Alinhado ao item "Programas", à direita do Menu Iniciar.
; ------------------------------------------------------------
menu_programas_obter_posicao:
    push r8
    push r9
    push r10
    push r11

    call menu_iniciar_obter_posicao
    mov r8d, eax    ; menu x
    mov r9d, ebx    ; menu y
    mov r10d, ecx   ; menu larg
    ; r11d = menu alt (não usado)

    ; x = menu_x + menu_largura - 4 (sobrepõe borda como Win95)
    mov eax, r8d
    add eax, r10d
    sub eax, 4

    ; y alinhado ao item Programas
    mov ebx, r9d
    add ebx, MENU_INICIAR_ITEM_PROGRAMAS_YOFF

    mov ecx, MENU_PROGRAMAS_LARGURA
    mov edx, MENU_PROGRAMAS_ALTURA

    ; Ajuste simples para não sair da tela (direita/baixo)
    ; Se x + largura > fb_largura => reposiciona para a esquerda do menu
    push rax
    push rbx
    push rcx
    push rdx
    mov r11d, [fb_info + 8]     ; largura tela
    mov r8d, eax
    add r8d, ecx
    cmp r8d, r11d
    jbe .ok_x
    ; abre para a esquerda
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ; eax era x
    call menu_iniciar_obter_posicao
    ; eax=menu_x
    sub eax, MENU_PROGRAMAS_LARGURA
    add eax, 4
    jmp .x_pronto
.ok_x:
    pop rdx
    pop rcx
    pop rbx
    pop rax
.x_pronto:
    ; Ajuste vertical (baixo)
    push rax
    mov r8d, [fb_info + 16]     ; altura tela
    sub r8d, BARRA_TAREFAS_ALTURA
    mov r9d, ebx
    add r9d, edx
    cmp r9d, r8d
    jbe .ok_y
    ; sobe para caber
    mov ebx, r8d
    sub ebx, edx
    cmp ebx, 0
    jge .ok_y
    xor ebx, ebx
.ok_y:
    pop rax

    pop r11
    pop r10
    pop r9
    pop r8
    ret

; ------------------------------------------------------------
; menu_programas_item_terminal_hit
; Entrada: EAX=x, EBX=y
; Saída: AL=1 se dentro do item Terminal no submenu
; ------------------------------------------------------------
menu_programas_item_terminal_hit:
    push rbx
    push rcx
    push rdx
    push r8
    push r9
    push r10
    push r11

    mov r8d, eax
    mov r9d, ebx
    call menu_programas_obter_posicao
    mov r10d, eax
    mov r11d, ebx

    ; item: x+4, y+2, w=largura-8, h=28
    mov eax, r10d
    add eax, 4
    mov ebx, r11d
    add ebx, MENU_PROGRAMAS_ITEM_YOFF
    mov ecx, ecx
    sub ecx, 8
    mov edx, MENU_PROGRAMAS_ITEM_ALTURA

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
; menu_programas_item_instalador_hit
; Entrada: EAX=x, EBX=y
; Saída: AL=1 se dentro do item Instalador no submenu
; ------------------------------------------------------------
menu_programas_item_instalador_hit:
    push rbx
    push rcx
    push rdx
    push r8
    push r9
    push r10
    push r11

    mov r8d, eax
    mov r9d, ebx
    call menu_programas_obter_posicao
    mov r10d, eax
    mov r11d, ebx

    mov eax, r10d
    add eax, 4
    mov ebx, r11d
    add ebx, MENU_PROGRAMAS_ITEM2_YOFF
    mov ecx, ecx
    sub ecx, 8
    mov edx, MENU_PROGRAMAS_ITEM_ALTURA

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
; menu_programas_ponto_dentro
; Entrada: EAX=x, EBX=y
; Saída: AL=1 se dentro do submenu Programas
; ------------------------------------------------------------
menu_programas_ponto_dentro:
    push rbx
    push rcx
    push rdx
    push r8
    push r9
    push r10
    push r11

    mov r8d, eax
    mov r9d, ebx
    call menu_programas_obter_posicao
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
; menu_iniciar_desenhar_item_desligar
; Desenha o item "Desligar..." (com destaque no hover)
; Entrada: R8D=x menu, R9D=y menu, R10D=largura, R11D=altura
; ------------------------------------------------------------
menu_iniciar_desenhar_item_desligar:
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
    push r12
    push r13

    mov r12d, r8d
    mov r13d, r9d

    ; retângulo do item
    mov eax, r13d
    add eax, r11d
    sub eax, 36
    mov ebx, MENU_INICIAR_ITEM_ALTURA
    mov ecx, r10d
    sub ecx, MENU_INICIAR_FAIXA_LARGURA + 8
    mov edx, r12d
    add edx, MENU_INICIAR_FAIXA_LARGURA + 4

    cmp byte [menu_desligar_hover], 1
    je .selecionado
    mov edi, MENU_INICIAR_COR_FUNDO
    jmp .pinta_fundo
.selecionado:
    mov edi, MENU_INICIAR_COR_SELECAO
.pinta_fundo:
    push rax
    push rbx
    push rcx
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx
    pop rcx
    pop rbx
    pop rax

    ; Ícone pequeno (desligar)
    mov edi, r12d
    add edi, MENU_INICIAR_FAIXA_LARGURA + 10
    mov eax, r13d
    add eax, r11d
    sub eax, 34
    mov esi, eax
    call menu_iniciar_desenhar_icone_desligar

    ; Texto "Desligar..."
    lea rsi, [rel menu_iniciar_texto_desligar]
    mov edx, menu_iniciar_texto_desligar_fim - menu_iniciar_texto_desligar
    mov edi, r12d
    add edi, MENU_INICIAR_FAIXA_LARGURA + 36
    mov eax, r13d
    add eax, r11d
    sub eax, 30
    mov r9d, eax
    cmp byte [menu_desligar_hover], 1
    je .texto_sel
    mov ebx, MENU_INICIAR_COR_PRETO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string
    jmp .fim
.texto_sel:
    mov ebx, MENU_INICIAR_COR_TEXTO_SELECAO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string

.fim:
    pop r13
    pop r12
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
; menu_iniciar_desenhar_item_programas
; Desenha o item "Programas" (com destaque se submenu ativo)
; Entrada: R8D=x menu, R9D=y menu, R10D=largura, R11D=altura
; ------------------------------------------------------------
menu_iniciar_desenhar_item_programas:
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
    push r12
    push r13

    ; salvar base
    mov r12d, r8d
    mov r13d, r9d

    ; retângulo do item
    mov eax, r13d
    add eax, MENU_INICIAR_ITEM_PROGRAMAS_YOFF
    mov ebx, MENU_INICIAR_ITEM_ALTURA
    mov ecx, r10d
    sub ecx, MENU_INICIAR_FAIXA_LARGURA + 8
    mov edx, r12d
    add edx, MENU_INICIAR_FAIXA_LARGURA + 4

    ; fundo (selecionado ou normal)
    cmp byte [menu_programas_submenu_aberto], 1
    je .selecionado
    mov edi, MENU_INICIAR_COR_FUNDO
    jmp .pinta_fundo
.selecionado:
    mov edi, MENU_INICIAR_COR_SELECAO
.pinta_fundo:
    push rax
    push rbx
    push rcx
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx
    pop rcx
    pop rbx
    pop rax

    ; Ícone pequeno (Programas)
    mov edi, r12d
    add edi, MENU_INICIAR_FAIXA_LARGURA + 10
    mov eax, r13d
    add eax, MENU_INICIAR_ITEM_PROGRAMAS_YOFF + 6
    mov esi, eax
    call menu_iniciar_desenhar_icone_programas

    ; Texto "Programas"
    lea rsi, [rel menu_iniciar_texto_programas]
    mov edx, menu_iniciar_texto_programas_fim - menu_iniciar_texto_programas
    mov edi, r12d
    add edi, MENU_INICIAR_FAIXA_LARGURA + 36
    mov r9d, r13d
    add r9d, MENU_INICIAR_ITEM_PROGRAMAS_YOFF + 6
    cmp byte [menu_programas_submenu_aberto], 1
    je .texto_sel
    mov ebx, MENU_INICIAR_COR_PRETO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string
    jmp .seta
.texto_sel:
    mov ebx, MENU_INICIAR_COR_TEXTO_SELECAO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string

.seta:
    ; Seta ">" à direita (pequeno triângulo/chevron) estilo Win95
    ; cor da seta
    cmp byte [menu_programas_submenu_aberto], 1
    je .seta_sel
    mov edi, MENU_INICIAR_COR_PRETO
    jmp .desenha_seta
.seta_sel:
    mov edi, MENU_INICIAR_COR_TEXTO_SELECAO
.desenha_seta:
    ; base x da seta (perto da borda direita do menu)
    mov edx, r12d
    add edx, r10d
    sub edx, 14
    ; y topo da seta
    mov eax, r13d
    add eax, MENU_INICIAR_ITEM_PROGRAMAS_YOFF + 10
    ; desenha chevron 4 linhas
    ; linha 1: 1px
    mov ebx, 1
    mov ecx, 1
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx
    ; linha 2
    mov eax, r13d
    add eax, MENU_INICIAR_ITEM_PROGRAMAS_YOFF + 11
    mov ebx, 1
    mov ecx, 2
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx
    ; linha 3
    mov eax, r13d
    add eax, MENU_INICIAR_ITEM_PROGRAMAS_YOFF + 12
    mov ebx, 1
    mov ecx, 3
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx
    ; linha 4
    mov eax, r13d
    add eax, MENU_INICIAR_ITEM_PROGRAMAS_YOFF + 13
    mov ebx, 1
    mov ecx, 2
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx
    ; linha 5
    mov eax, r13d
    add eax, MENU_INICIAR_ITEM_PROGRAMAS_YOFF + 14
    mov ebx, 1
    mov ecx, 1
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx

    pop r13
    pop r12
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
; menu_programas_desenhar_icone_terminal
; Entrada: EDI=x, ESI=y
; ------------------------------------------------------------
menu_programas_desenhar_icone_terminal:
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

    ; moldura monitor
    mov edi, 0x00C0C0C0
    mov eax, r9d
    add eax, 1
    mov ebx, 12
    mov ecx, 16
    mov edx, r8d
    call barra_tarefas_preencher_retangulo

    ; tela preta
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 3
    mov ebx, 8
    mov ecx, 12
    mov edx, r8d
    add edx, 2
    call barra_tarefas_preencher_retangulo

    ; borda escura
    mov edi, 0x00808080
    mov eax, r9d
    add eax, 1
    mov ebx, 1
    mov ecx, 16
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00808080
    mov eax, r9d
    add eax, 1
    mov ebx, 12
    mov ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 12
    mov ebx, 1
    mov ecx, 16
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 1
    mov ebx, 12
    mov ecx, 1
    mov edx, r8d
    add edx, 15
    call barra_tarefas_preencher_retangulo

    ; prompt ">_"
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 5
    mov ebx, 1
    mov ecx, 2
    mov edx, r8d
    add edx, 4
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 7
    mov ebx, 1
    mov ecx, 3
    mov edx, r8d
    add edx, 4
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 8
    mov ebx, 1
    mov ecx, 3
    mov edx, r8d
    add edx, 8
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

; ------------------------------------------------------------
; menu_programas_desenhar_icone_instalador
; Entrada: EDI=x, ESI=y
; ------------------------------------------------------------
menu_programas_desenhar_icone_instalador:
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
    ; caixa
    mov edi, 0x00C0C0C0
    mov eax, r9d
    add eax, 2
    mov ebx, 12
    mov ecx, 14
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    ; borda
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 2
    mov ebx, 1
    mov ecx, 14
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 13
    mov ebx, 1
    mov ecx, 14
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 2
    mov ebx, 12
    mov ecx, 1
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 2
    mov ebx, 12
    mov ecx, 1
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo
    ; seta para baixo (instalar)
    mov edi, 0x00008000
    mov eax, r9d
    add eax, 4
    mov ebx, 5
    mov ecx, 2
    mov edx, r8d
    add edx, 7
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00008000
    mov eax, r9d
    add eax, 9
    mov ebx, 1
    mov ecx, 6
    mov edx, r8d
    add edx, 5
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00008000
    mov eax, r9d
    add eax, 10
    mov ebx, 1
    mov ecx, 4
    mov edx, r8d
    add edx, 6
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00008000
    mov eax, r9d
    add eax, 11
    mov ebx, 1
    mov ecx, 2
    mov edx, r8d
    add edx, 7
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

; ------------------------------------------------------------
; menu_programas_desenhar_item_instalador
; Entrada: R8D=x submenu, R9D=y submenu, R10D=largura, R11D=altura
; ------------------------------------------------------------
menu_programas_desenhar_item_instalador:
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
    push r12
    push r13
    mov r12d, r8d
    mov r13d, r9d
    mov eax, r13d
    add eax, MENU_PROGRAMAS_ITEM2_YOFF
    mov ebx, MENU_PROGRAMAS_ITEM_ALTURA
    mov ecx, r10d
    sub ecx, 8
    mov edx, r12d
    add edx, 4
    cmp byte [menu_programas_item2_hover], 1
    je .sel
    mov edi, MENU_INICIAR_COR_FUNDO
    jmp .pinta
.sel:
    mov edi, MENU_INICIAR_COR_SELECAO
.pinta:
    push rax
    push rbx
    push rcx
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx
    pop rcx
    pop rbx
    pop rax

    mov edi, r12d
    add edi, 10
    mov eax, r13d
    add eax, MENU_PROGRAMAS_ITEM2_YOFF + 6
    mov esi, eax
    call menu_programas_desenhar_icone_instalador

    lea rsi, [rel menu_programas_texto_instalador]
    mov edx, menu_programas_texto_instalador_fim - menu_programas_texto_instalador
    mov edi, r12d
    add edi, 34
    mov r9d, r13d
    add r9d, MENU_PROGRAMAS_ITEM2_YOFF + 6
    cmp byte [menu_programas_item2_hover], 1
    je .txt_sel
    mov ebx, MENU_INICIAR_COR_PRETO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string
    jmp .fim
.txt_sel:
    mov ebx, MENU_INICIAR_COR_TEXTO_SELECAO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string
.fim:
    pop r13
    pop r12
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
; menu_programas_desenhar_item_terminal
; Entrada: R8D=x submenu, R9D=y submenu, R10D=largura, R11D=altura
; ------------------------------------------------------------
menu_programas_desenhar_item_terminal:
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
    push r12
    push r13

    mov r12d, r8d
    mov r13d, r9d

    ; fundo do item
    mov eax, r13d
    add eax, MENU_PROGRAMAS_ITEM_YOFF
    mov ebx, MENU_PROGRAMAS_ITEM_ALTURA
    mov ecx, r10d
    sub ecx, 8
    mov edx, r12d
    add edx, 4
    cmp byte [menu_programas_item_hover], 1
    je .sel
    mov edi, MENU_INICIAR_COR_FUNDO
    jmp .pinta
.sel:
    mov edi, MENU_INICIAR_COR_SELECAO
.pinta:
    push rax
    push rbx
    push rcx
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx
    pop rcx
    pop rbx
    pop rax

    ; ícone
    mov edi, r12d
    add edi, 10
    mov eax, r13d
    add eax, MENU_PROGRAMAS_ITEM_YOFF + 6
    mov esi, eax
    call menu_programas_desenhar_icone_terminal

    ; texto
    lea rsi, [rel menu_programas_texto_terminal]
    mov edx, menu_programas_texto_terminal_fim - menu_programas_texto_terminal
    mov edi, r12d
    add edi, 34
    mov r9d, r13d
    add r9d, MENU_PROGRAMAS_ITEM_YOFF + 6
    cmp byte [menu_programas_item_hover], 1
    je .txt_sel
    mov ebx, MENU_INICIAR_COR_PRETO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string
    jmp .fim
.txt_sel:
    mov ebx, MENU_INICIAR_COR_TEXTO_SELECAO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string

.fim:
    pop r13
    pop r12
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
; menu_programas_desenhar
; Desenha submenu "Programas" (estilo Win95)
; ------------------------------------------------------------
menu_programas_desenhar:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push r8
    push r9
    push r10
    push r11

    cmp byte [fb_info + 27], 0
    je .fim

    call menu_programas_obter_posicao
    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx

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

    ; Item "Terminal"
    call menu_programas_desenhar_item_terminal
    ; Item 2: Instalador (RAM) / PAC (disco)
    cmp byte [origem_boot_disco], 1
    jne .item2_instalador
    call menu_programas_desenhar_item_pac
    jmp .item2_fim
.item2_instalador:
    call menu_programas_desenhar_item_instalador
.item2_fim:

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
; menu_programas_limpar_area
; Restaura o fundo da área do submenu (sem tocar no menu principal)
; ------------------------------------------------------------
menu_programas_limpar_area:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push r8
    push r9
    push r10
    push r11

    call menu_programas_obter_posicao
    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx

    mov edi, COR_FUNDO_INTERFACE
    mov eax, r9d
    mov ebx, r11d
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo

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
; menu_programas_redesenhar_item_terminal
; ------------------------------------------------------------
menu_programas_redesenhar_item_terminal:
    push rax
    push rbx
    push r8
    push r9
    push r10
    push r11

    cmp byte [menu_programas_submenu_aberto], 0
    je .fim
    call cursor_ocultar
    call menu_programas_obter_posicao
    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx
    call menu_programas_desenhar_item_terminal
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; menu_programas_redesenhar_item_instalador
; (item 2: Instalador no RAM, PAC no disco)
; ------------------------------------------------------------
menu_programas_redesenhar_item_instalador:
    push rax
    push rbx
    push r8
    push r9
    push r10
    push r11

    cmp byte [menu_programas_submenu_aberto], 0
    je .fim
    call cursor_ocultar
    call menu_programas_obter_posicao
    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx
    cmp byte [origem_boot_disco], 1
    jne .inst
    call menu_programas_desenhar_item_pac
    jmp .pos
.inst:
    call menu_programas_desenhar_item_instalador
.pos:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; menu_programas_abrir
; ------------------------------------------------------------
menu_programas_abrir:
    push rax
    push rbx
    cmp byte [menu_iniciar_aberto], 0
    je .fim
    cmp byte [menu_programas_submenu_aberto], 1
    je .fim
    mov byte [menu_programas_submenu_aberto], 1
    mov byte [menu_programas_item_hover], 0
    mov byte [menu_programas_item2_hover], 0
    call cursor_ocultar
    ; redesenha item Programas destacado
    call menu_iniciar_obter_posicao
    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx
    call menu_iniciar_desenhar_item_programas
    call menu_programas_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.fim:
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; menu_programas_fechar
; ------------------------------------------------------------
menu_programas_fechar:
    push rax
    push rbx
    push r8
    push r9
    push r10
    push r11

    cmp byte [menu_programas_submenu_aberto], 0
    je .fim
    mov byte [menu_programas_submenu_aberto], 0
    mov byte [menu_programas_item_hover], 0
    mov byte [menu_programas_item2_hover], 0

    call cursor_ocultar
    call menu_programas_limpar_area
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao

.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; menu_iniciar_atualizar_hover_programas
; Abre/fecha submenu Programas conforme posição do mouse.
; ------------------------------------------------------------
menu_iniciar_atualizar_hover_programas:
    push rax
    push rbx

    cmp byte [menu_iniciar_aberto], 0
    je .fim

    ; Mouse sobre item "Programas" => abrir
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_iniciar_item_programas_hit
    cmp al, 1
    je .abrir

    ; Se submenu aberto e mouse sobre submenu => manter aberto (e atualizar hover do item)
    cmp byte [menu_programas_submenu_aberto], 0
    je .fim
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_programas_ponto_dentro
    cmp al, 1
    je .dentro_submenu

    ; Saiu das regiões: fecha submenu
    mov byte [menu_programas_item_hover], 0
    call menu_programas_fechar
    jmp .fim

.dentro_submenu:
    ; hover terminal
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_programas_item_terminal_hit
    cmp al, 1
    je .hover_term
    cmp byte [menu_programas_item_hover], 0
    je .chk_inst
    mov byte [menu_programas_item_hover], 0
    call menu_programas_redesenhar_item_terminal
    jmp .chk_inst
.hover_term:
    cmp byte [menu_programas_item_hover], 1
    je .chk_inst
    mov byte [menu_programas_item_hover], 1
    call menu_programas_redesenhar_item_terminal
.chk_inst:
    ; hover instalador
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_programas_item_instalador_hit
    cmp al, 1
    je .hover_inst
    cmp byte [menu_programas_item2_hover], 0
    je .fim
    mov byte [menu_programas_item2_hover], 0
    call menu_programas_redesenhar_item_instalador
    jmp .fim
.hover_inst:
    cmp byte [menu_programas_item2_hover], 1
    je .fim
    mov byte [menu_programas_item2_hover], 1
    call menu_programas_redesenhar_item_instalador
    jmp .fim

.abrir:
    call menu_programas_abrir

.fim:
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; menu_iniciar_atualizar_hover_desligar
; Destaca/remove destaque do item "Desligar..." no hover.
; ------------------------------------------------------------
menu_iniciar_atualizar_hover_desligar:
    push rax
    push rbx
    push r8
    push r9
    push r10
    push r11

    cmp byte [menu_iniciar_aberto], 0
    je .fim

    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_iniciar_item_desligar_hit
    cmp al, 1
    je .hover

    ; fora do item
    cmp byte [menu_desligar_hover], 0
    je .fim
    mov byte [menu_desligar_hover], 0
    jmp .redesenhar

.hover:
    cmp byte [menu_desligar_hover], 1
    je .fim
    mov byte [menu_desligar_hover], 1

.redesenhar:
    call cursor_ocultar
    call menu_iniciar_obter_posicao
    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx
    call menu_iniciar_desenhar_item_desligar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao

.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; menu_iniciar_desenhar_icone_programas
; Entrada: EDI=x, ESI=y (topo do ícone 16x16)
; Ícone simples de pasta/programas (Win95-like)
; ------------------------------------------------------------
menu_iniciar_desenhar_icone_programas:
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

    ; aba da pasta (parte de trás)
    mov edi, 0x00D6B25A
    mov eax, r9d
    add eax, 2
    mov ebx, 3
    mov ecx, 7
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo

    ; corpo da pasta
    mov edi, 0x00F3D46B
    mov eax, r9d
    add eax, 4
    mov ebx, 10
    mov ecx, 16
    mov edx, r8d
    add edx, 0
    call barra_tarefas_preencher_retangulo

    ; contorno superior da aba
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 2
    mov ebx, 1
    mov ecx, 7
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    ; lateral esquerda aba
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 2
    mov ebx, 3
    mov ecx, 1
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo

    ; borda superior corpo
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 4
    mov ebx, 1
    mov ecx, 16
    mov edx, r8d
    add edx, 0
    call barra_tarefas_preencher_retangulo
    ; borda esquerda corpo
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 4
    mov ebx, 10
    mov ecx, 1
    mov edx, r8d
    add edx, 0
    call barra_tarefas_preencher_retangulo
    ; borda inferior
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 13
    mov ebx, 1
    mov ecx, 16
    mov edx, r8d
    add edx, 0
    call barra_tarefas_preencher_retangulo
    ; borda direita
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 4
    mov ebx, 10
    mov ecx, 1
    mov edx, r8d
    add edx, 15
    call barra_tarefas_preencher_retangulo

    ; detalhe interno (janela/programa pequeno) para sugerir "Programas"
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 7
    mov ebx, 5
    mov ecx, 6
    mov edx, r8d
    add edx, 7
    call barra_tarefas_preencher_retangulo
    ; topo azul/violeta da mini janela
    mov edi, 0x00400080
    mov eax, r9d
    add eax, 7
    mov ebx, 1
    mov ecx, 6
    mov edx, r8d
    add edx, 7
    call barra_tarefas_preencher_retangulo
    ; contorno mini janela
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 11
    mov ebx, 1
    mov ecx, 6
    mov edx, r8d
    add edx, 7
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 7
    mov ebx, 5
    mov ecx, 1
    mov edx, r8d
    add edx, 12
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

    ; monitor (caixa violeta)
    mov edi, 0x00400080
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

menu_iniciar_texto_programas: db 'Programas'
menu_iniciar_texto_programas_fim:

; ------------------------------------------------------------
; menu_programas_desenhar_icone_pac
; Entrada: EDI=x, ESI=y (topo do ícone 16x16)
; Ícone simples de pacote
; ------------------------------------------------------------
menu_programas_desenhar_icone_pac:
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

    ; caixa
    mov edi, 0x00D4A05A
    mov eax, r9d
    add eax, 3
    mov ebx, 11
    mov ecx, 14
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo

    ; tampa
    mov edi, 0x00B07030
    mov eax, r9d
    add eax, 2
    mov ebx, 3
    mov ecx, 16
    mov edx, r8d
    call barra_tarefas_preencher_retangulo

    ; fita vertical
    mov edi, 0x00F0D060
    mov eax, r9d
    add eax, 2
    mov ebx, 12
    mov ecx, 2
    mov edx, r8d
    add edx, 7
    call barra_tarefas_preencher_retangulo

    ; contorno
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 2
    mov ebx, 1
    mov ecx, 16
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 13
    mov ebx, 1
    mov ecx, 16
    mov edx, r8d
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

; ------------------------------------------------------------
; menu_programas_desenhar_item_pac
; Entrada: R8D=x submenu, R9D=y submenu, R10D=largura, R11D=altura
; ------------------------------------------------------------
menu_programas_desenhar_item_pac:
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
    push r12
    push r13

    mov r12d, r8d
    mov r13d, r9d

    ; retângulo do item (slot 2)
    mov eax, r13d
    add eax, MENU_PROGRAMAS_ITEM2_YOFF
    mov ebx, MENU_PROGRAMAS_ITEM_ALTURA
    mov ecx, r10d
    sub ecx, 8
    mov edx, r12d
    add edx, 4

    cmp byte [menu_programas_item2_hover], 1
    je .selecionado
    mov edi, MENU_INICIAR_COR_FUNDO
    jmp .pinta_fundo
.selecionado:
    mov edi, MENU_INICIAR_COR_SELECAO
.pinta_fundo:
    push rax
    push rbx
    push rcx
    push rdx
    call barra_tarefas_preencher_retangulo
    pop rdx
    pop rcx
    pop rbx
    pop rax

    ; ícone
    mov edi, r12d
    add edi, 10
    mov esi, r13d
    add esi, MENU_PROGRAMAS_ITEM2_YOFF + 6
    call menu_programas_desenhar_icone_pac

    ; texto
    lea rsi, [rel menu_programas_texto_pac]
    mov edx, menu_programas_texto_pac_fim - menu_programas_texto_pac
    mov edi, r12d
    add edi, 34
    mov r9d, r13d
    add r9d, MENU_PROGRAMAS_ITEM2_YOFF + 6
    cmp byte [menu_programas_item2_hover], 1
    je .txt_sel
    mov ebx, MENU_INICIAR_COR_PRETO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string
    jmp .fim
.txt_sel:
    mov ebx, MENU_INICIAR_COR_TEXTO_SELECAO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string

.fim:
    pop r13
    pop r12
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

menu_programas_texto_terminal: db 'Terminal'
menu_programas_texto_terminal_fim:

menu_programas_texto_instalador: db 'Instalador'
menu_programas_texto_instalador_fim:

menu_programas_texto_pac: db 'PAC'
menu_programas_texto_pac_fim:

menu_iniciar_texto_desligar: db 'Desligar...'
menu_iniciar_texto_desligar_fim:
