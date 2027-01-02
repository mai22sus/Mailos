; ============================================================
; MailOS - Interface gráfica
; Botão Iniciar (estilo clássico Windows 95) + interação mouse
; ============================================================

INICIAR_BOTAO_X       equ 4
INICIAR_BOTAO_LARGURA equ 96
INICIAR_BOTAO_ALTURA  equ 30
INICIAR_BOTAO_MARGEM_Y equ 5

INICIAR_COR_FUNDO  equ 0x00C0C0C0
INICIAR_COR_TEXTO  equ 0x00000000
INICIAR_COR_CLARA  equ 0x00FFFFFF
INICIAR_COR_CINZA  equ 0x00DFDFDF
INICIAR_COR_ESCURO equ 0x00808080
INICIAR_COR_PRETO  equ 0x00000000

; Estado
iniciar_pressionado:  db 0      ; 1 enquanto botão esquerdo está pressionado sobre o botão Iniciar
iniciar_botao_estado: db 0      ; 0=normal, 1=pressionado visual
iniciar_mouse_antes:  db 0      ; estado anterior do botão esquerdo (bit0)
iniciar_pad:          db 0

iniciar_texto: db 'Iniciar', 0

; Logo pequeno capturado do logo.jpg (20x20 pixels, RGB 0x00RRGGBB)
INICIAR_LOGO_TAM equ 20
INICIAR_LOGO_SRC equ 80  ; área fonte (80x80) amostrada do centro da tela
iniciar_logo_pixels: times (INICIAR_LOGO_TAM * INICIAR_LOGO_TAM) dd 0
iniciar_logo_ok: db 0
iniciar_logo_pad2: db 0,0,0

; ------------------------------------------------------------
; iniciar_botao_obter_posicao
; Saída:
;   EAX = x
;   EBX = y
;   ECX = largura
;   EDX = altura
; ------------------------------------------------------------
iniciar_botao_obter_posicao:
    mov eax, INICIAR_BOTAO_X
    mov ebx, [fb_info + 16]
    sub ebx, BARRA_TAREFAS_ALTURA
    add ebx, INICIAR_BOTAO_MARGEM_Y
    mov ecx, INICIAR_BOTAO_LARGURA
    mov edx, INICIAR_BOTAO_ALTURA
    ret

; ------------------------------------------------------------
; iniciar_desenhar_char_negrito
; Desenha 1 caractere em negrito (mesma fonte 8x16, espessura +1px).
; Entrada:
;   AL  = caractere ASCII
;   EDI = x
;   ESI = y
;   EBX = cor do texto (0x00RRGGBB)
;   ECX = cor de fundo (0xFFFFFFFF = transparente)
; Saída:
;   EAX = avanço (largura) do caractere
; ------------------------------------------------------------
iniciar_desenhar_char_negrito:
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
    push r14

    mov r8d, edi            ; x base
    mov r9d, esi            ; y base
    mov r10d, ebx           ; fg
    mov r11d, ecx           ; bg
    movzx ecx, al           ; char

    cmp ecx, FONTE_ASCII_INICIO
    jb .fallback
    cmp ecx, FONTE_ASCII_FIM
    ja .fallback
    sub ecx, FONTE_ASCII_INICIO
    jmp .ok
.fallback:
    mov ecx, ('?' - FONTE_ASCII_INICIO)
.ok:
    mov r13d, ecx           ; glyph index

    lea rsi, [rel fonte_larguras]
    movzx eax, byte [rsi + rcx]
    mov r12d, eax           ; advance

    lea rsi, [rel fonte_bitmap]
    mov eax, r13d
    shl eax, 4
    add rsi, rax            ; rsi = glyph ptr

    xor ebx, ebx            ; row
.row:
    cmp ebx, FONTE_ALTURA
    jae .fim
    movzx edx, byte [rsi + rbx] ; row bits
    xor ecx, ecx            ; col
.col:
    cmp ecx, FONTE_LARGURA
    jae .next_row

    mov eax, 0x80
    push rcx
    shr eax, cl
    pop rcx
    test edx, eax
    jz .bg

    ; pixel foreground
    push rbx
    push rcx
    push rdx
    mov eax, r8d
    add eax, ecx            ; x
    mov edi, r9d
    add edi, ebx            ; y
    mov ebx, edi            ; y
    mov edi, r10d           ; fg
    call desenho_colocar_pixel
    pop rdx
    pop rcx
    pop rbx

    ; pixel foreground +1 (negrito)
    push rbx
    push rcx
    push rdx
    mov eax, r8d
    add eax, ecx
    add eax, 1              ; x+1
    mov edi, r9d
    add edi, ebx
    mov ebx, edi
    mov edi, r10d
    call desenho_colocar_pixel
    pop rdx
    pop rcx
    pop rbx
    jmp .next_col

.bg:
    cmp r11d, TEXTO_FUNDO_TRANSPARENTE
    je .next_col
    push rbx
    push rcx
    push rdx
    mov eax, r8d
    add eax, ecx
    mov edi, r9d
    add edi, ebx
    mov ebx, edi
    mov edi, r11d           ; bg
    call desenho_colocar_pixel
    pop rdx
    pop rcx
    pop rbx

.next_col:
    inc ecx
    jmp .col
.next_row:
    inc ebx
    jmp .row

.fim:
    mov eax, r12d
    pop r14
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
    ret

; ------------------------------------------------------------
; iniciar_capturar_logo
; Captura uma miniatura 20x20 do centro da tela (onde o logo.jpg
; foi exibido) para usar no botão Iniciar.
; Deve ser chamado enquanto o logo.jpg está na tela.
; ------------------------------------------------------------
iniciar_capturar_logo:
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

    cmp byte [fb_info + 27], 0
    je .fim

    ; origem (canto superior esquerdo da área 80x80 central)
    mov eax, [fb_info + 12]
    sub eax, INICIAR_LOGO_SRC
    shr eax, 1
    mov r8d, eax                ; src_x
    mov eax, [fb_info + 16]
    sub eax, INICIAR_LOGO_SRC
    shr eax, 1
    mov r9d, eax                ; src_y

    xor r10d, r10d              ; dy
.linha:
    cmp r10d, INICIAR_LOGO_TAM
    jae .ok
    xor r11d, r11d              ; dx
.col:
    cmp r11d, INICIAR_LOGO_TAM
    jae .prox_linha

    ; sample_x = src_x + dx * (INICIAR_LOGO_SRC/INICIAR_LOGO_TAM)
    mov eax, r11d
    imul eax, (INICIAR_LOGO_SRC / INICIAR_LOGO_TAM)
    add eax, r8d
    mov r12d, eax
    ; sample_y = src_y + dy * (INICIAR_LOGO_SRC/INICIAR_LOGO_TAM)
    mov eax, r10d
    imul eax, (INICIAR_LOGO_SRC / INICIAR_LOGO_TAM)
    add eax, r9d
    mov r13d, eax

    mov eax, r12d
    mov ebx, r13d
    call desenho_ler_pixel      ; EAX = 0x00RRGGBB

    ; guardar no buffer
    mov ecx, r10d
    imul ecx, INICIAR_LOGO_TAM
    add ecx, r11d
    lea rdi, [rel iniciar_logo_pixels]
    mov [rdi + rcx*4], eax

    inc r11d
    jmp .col
.prox_linha:
    inc r10d
    jmp .linha

.ok:
    mov byte [iniciar_logo_ok], 1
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
; iniciar_desenhar_logo
; Entrada:
;   EDI = x
;   ESI = y
; Desenha logo 20x20 capturado do logo.jpg
; ------------------------------------------------------------
iniciar_desenhar_logo:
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

    mov r8d, edi    ; x base
    mov r9d, esi    ; y base

    cmp byte [iniciar_logo_ok], 0
    jne .desenhar_bitmap

    ; fallback: quadradinho simples se não capturou
    mov edi, 0x006A00B0
    mov eax, r9d
    mov ebx, INICIAR_LOGO_TAM
    mov ecx, INICIAR_LOGO_TAM
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw
    jmp .fim

.desenhar_bitmap:
    xor r10d, r10d  ; dy
.linha:
    cmp r10d, INICIAR_LOGO_TAM
    jae .fim
    xor r11d, r11d  ; dx
.col:
    cmp r11d, INICIAR_LOGO_TAM
    jae .prox_linha

    mov eax, r10d
    imul eax, INICIAR_LOGO_TAM
    add eax, r11d
    lea rsi, [rel iniciar_logo_pixels]
    mov edi, [rsi + rax*4]      ; cor

    mov eax, r8d
    add eax, r11d
    mov ebx, r9d
    add ebx, r10d
    call desenho_colocar_pixel

    inc r11d
    jmp .col
.prox_linha:
    inc r10d
    jmp .linha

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
; iniciar_botao_desenhar
; Desenha o botão Iniciar (normal ou pressionado).
; Usa iniciar_botao_estado.
; ------------------------------------------------------------
iniciar_botao_desenhar:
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

    cmp byte [fb_info + 27], 0
    je .fim

    call iniciar_botao_obter_posicao
    mov r8d, eax    ; x
    mov r9d, ebx    ; y
    mov r10d, ecx   ; largura
    mov r11d, edx   ; altura

    ; Fundo
    mov edi, INICIAR_COR_FUNDO
    mov eax, r9d
    mov ebx, r11d
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw

    cmp byte [iniciar_botao_estado], 1
    je .pressionado

    ; --- Estado normal (relevo para fora) ---
    ; topo branco
    mov edi, INICIAR_COR_CLARA
    mov eax, r9d
    mov ebx, 1
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw
    ; esquerda branca
    mov edi, INICIAR_COR_CLARA
    mov eax, r9d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw
    ; topo interno cinza claro
    mov edi, INICIAR_COR_CINZA
    mov eax, r9d
    add eax, 1
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 2
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo_raw
    ; esquerda interna cinza claro
    mov edi, INICIAR_COR_CINZA
    mov eax, r9d
    add eax, 1
    mov ebx, r11d
    sub ebx, 2
    mov ecx, 1
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo_raw
    ; base preta
    mov edi, INICIAR_COR_PRETO
    mov eax, r9d
    add eax, r11d
    sub eax, 1
    mov ebx, 1
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw
    ; direita preta
    mov edi, INICIAR_COR_PRETO
    mov eax, r9d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 1
    call barra_tarefas_preencher_retangulo_raw
    ; base interna cinza escuro
    mov edi, INICIAR_COR_ESCURO
    mov eax, r9d
    add eax, r11d
    sub eax, 2
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw
    ; direita interna cinza escuro
    mov edi, INICIAR_COR_ESCURO
    mov eax, r9d
    add eax, 1
    mov ebx, r11d
    sub ebx, 2
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 2
    call barra_tarefas_preencher_retangulo_raw

    xor r12d, r12d     ; deslocamento conteúdo x
    xor r13d, r13d     ; deslocamento conteúdo y
    jmp .conteudo

.pressionado:
    ; --- Estado pressionado (relevo invertido) ---
    ; topo preto
    mov edi, INICIAR_COR_PRETO
    mov eax, r9d
    mov ebx, 1
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw
    ; esquerda preta
    mov edi, INICIAR_COR_PRETO
    mov eax, r9d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw
    ; topo interno cinza escuro
    mov edi, INICIAR_COR_ESCURO
    mov eax, r9d
    add eax, 1
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 2
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo_raw
    ; esquerda interna cinza escuro
    mov edi, INICIAR_COR_ESCURO
    mov eax, r9d
    add eax, 1
    mov ebx, r11d
    sub ebx, 2
    mov ecx, 1
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo_raw
    ; base branca
    mov edi, INICIAR_COR_CLARA
    mov eax, r9d
    add eax, r11d
    sub eax, 1
    mov ebx, 1
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw
    ; direita branca
    mov edi, INICIAR_COR_CLARA
    mov eax, r9d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 1
    call barra_tarefas_preencher_retangulo_raw
    ; base interna cinza claro
    mov edi, INICIAR_COR_CINZA
    mov eax, r9d
    add eax, r11d
    sub eax, 2
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo_raw
    ; direita interna cinza claro
    mov edi, INICIAR_COR_CINZA
    mov eax, r9d
    add eax, 1
    mov ebx, r11d
    sub ebx, 2
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 2
    call barra_tarefas_preencher_retangulo_raw

    mov r12d, 1     ; conteúdo desloca 1px ao pressionar
    mov r13d, 1

.conteudo:
    ; Logo 20x20 dentro do botão
    mov edi, r8d
    add edi, 8
    add edi, r12d
    mov esi, r9d
    add esi, 5
    add esi, r13d
    call iniciar_desenhar_logo

    ; Texto "Iniciar" (negrito, mesma fonte 8x16)
    mov eax, r9d
    add eax, 7
    add eax, r13d
    mov r10d, eax           ; y texto
    mov eax, r8d
    add eax, 30
    add eax, r12d
    mov r11d, eax           ; x texto

    lea rsi, [rel iniciar_texto]
    xor ecx, ecx            ; indice
.iniciar_texto_loop:
    cmp ecx, 7
    jae .fim
    mov al, [rsi + rcx]
    push rsi
    push rcx
    mov edi, r11d
    mov esi, r10d
    mov ebx, INICIAR_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call iniciar_desenhar_char_negrito
    mov edx, eax            ; avanço
    pop rcx
    pop rsi
    add r11d, edx
    inc ecx
    jmp .iniciar_texto_loop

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
; iniciar_ponto_no_botao
; Entrada: EAX=x, EBX=y
; Saída: AL=1 se dentro, AL=0 se fora
; ------------------------------------------------------------
iniciar_ponto_no_botao:
    push rbx
    push rcx
    push rdx
    push r8
    push r9
    push r10
    push r11

    mov r8d, eax    ; px
    mov r9d, ebx    ; py
    call iniciar_botao_obter_posicao
    ; eax=x, ebx=y, ecx=larg, edx=alt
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
; iniciar_processar_mouse
; Lê estado atual do mouse e trata clique no botão Iniciar.
; - Pressionar dentro: efeito pressionado
; - Soltar após pressionar: abre/fecha menu
; ------------------------------------------------------------
iniciar_processar_mouse:
    push rax
    push rbx
    push rcx
    push rdx

    mov al, [mouse_botoes]
    and al, 1               ; botão esquerdo
    mov cl, [iniciar_mouse_antes]

    ; borda de subida (clique)
    cmp al, 1
    jne .nao_pressionado_agora
    cmp cl, 0
    jne .ja_estava_pressionado

    ; clique começou: se dentro do botão, marcar pressionado
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call iniciar_ponto_no_botao
    cmp al, 1
    jne .clique_fora_botao

    mov byte [iniciar_pressionado], 1
    mov byte [iniciar_botao_estado], 1
    call cursor_ocultar
    call iniciar_botao_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualiza_antes

.clique_fora_botao:
    ; Se menu aberto e clique fora do botão/menu/submenu, fecha menu
    cmp byte [menu_iniciar_aberto], 0
    je .atualiza_antes
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_iniciar_ponto_dentro
    cmp al, 1
    je .clique_dentro_menu
    ; verificar submenu Programas (se aberto)
    cmp byte [menu_programas_submenu_aberto], 0
    je .fecha_menu_fora
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_programas_ponto_dentro
    cmp al, 1
    jne .fecha_menu_fora
    ; clique dentro do submenu: item Terminal?
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_programas_item_terminal_hit
    cmp al, 1
    jne .clique_item_instalador
    ; abre Terminal em janela
    mov byte [iniciar_botao_estado], 0
    mov byte [iniciar_pressionado], 0
    call menu_iniciar_fechar
    call terminal_janela_abrir_ou_focar
    jmp .atualiza_antes

.clique_item_instalador:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_programas_item_instalador_hit
    cmp al, 1
    jne .atualiza_antes
    mov byte [iniciar_botao_estado], 0
    mov byte [iniciar_pressionado], 0
    call menu_iniciar_fechar
    cmp byte [origem_boot_disco], 1
    jne .abre_instalador
    call app_pac_abrir
    jmp .atualiza_antes
.abre_instalador:
    call app_instalador_abrir
    jmp .atualiza_antes

.clique_dentro_menu:
    ; Clique dentro do menu: verificar item "Desligar..."
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_iniciar_item_desligar_hit
    cmp al, 1
    jne .clique_item_programas

    ; Abre diálogo de desligamento
    mov byte [iniciar_botao_estado], 0
    mov byte [iniciar_pressionado], 0
    call menu_iniciar_fechar
    call app_desligar_abrir
    call cursor_ocultar
    call app_desligar_redesenhar_modal
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualiza_antes

.clique_item_programas:
    ; Clique em "Programas" abre submenu (hover também abre)
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call menu_iniciar_item_programas_hit
    cmp al, 1
    jne .atualiza_antes
    call menu_programas_abrir
    jmp .atualiza_antes

.fecha_menu_fora:
    mov byte [iniciar_botao_estado], 0
    mov byte [iniciar_pressionado], 0
    call menu_iniciar_fechar
    jmp .atualiza_antes

.ja_estava_pressionado:
    ; mantém pressionado se ainda segurando dentro (visual)
    cmp byte [iniciar_pressionado], 1
    jne .atualiza_antes
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call iniciar_ponto_no_botao
    cmp al, 1
    je .garante_pressionado
    ; saiu da área com botão segurado: visual normal (mas ainda "pressionado" lógico)
    cmp byte [iniciar_botao_estado], 0
    je .atualiza_antes
    mov byte [iniciar_botao_estado], 0
    call cursor_ocultar
    call iniciar_botao_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualiza_antes
.garante_pressionado:
    cmp byte [iniciar_botao_estado], 1
    je .atualiza_antes
    mov byte [iniciar_botao_estado], 1
    call cursor_ocultar
    call iniciar_botao_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualiza_antes

.nao_pressionado_agora:
    ; borda de descida (soltou)
    cmp cl, 1
    jne .atualiza_antes
    cmp byte [iniciar_pressionado], 1
    jne .atualiza_antes

    ; estava pressionando o iniciar: soltar
    mov byte [iniciar_pressionado], 0
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call iniciar_ponto_no_botao
    cmp al, 1
    jne .soltou_fora

    ; Soltou dentro do botão: alterna menu
    cmp byte [menu_iniciar_aberto], 0
    je .abrir_menu
    ; fechar menu (e botão volta ao normal)
    mov byte [iniciar_botao_estado], 0
    call menu_iniciar_fechar
    ; menu_iniciar_fechar já redesenha botão/barra/relogio/cursor
    jmp .atualiza_antes

.abrir_menu:
    mov byte [iniciar_botao_estado], 1
    call cursor_ocultar
    call iniciar_botao_desenhar
    call menu_iniciar_abrir
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualiza_antes

.soltou_fora:
    ; Soltou fora: apenas restaura visual se necessário
    mov byte [iniciar_botao_estado], 0
    call cursor_ocultar
    call iniciar_botao_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualiza_antes

.atualiza_antes:
    ; Hover dos itens do menu (Programas/Desligar)
    cmp byte [menu_iniciar_aberto], 0
    je .salva_antes
    call menu_iniciar_atualizar_hover_programas
    call menu_iniciar_atualizar_hover_desligar

.salva_antes:
    mov al, [mouse_botoes]
    and al, 1
    mov [iniciar_mouse_antes], al

.fim:
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
