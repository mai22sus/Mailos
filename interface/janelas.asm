; ============================================================
; MailOS - Interface gráfica
; Sistema de janelas (Win95) - renderização, foco, movimento
; ============================================================

JANELA_MAX            equ 8
JANELA_TAM            equ 48
JANELA_TITULO_ALTURA  equ 20

; Offsets
J_OFF_ATIVA      equ 0
J_OFF_X          equ 4
J_OFF_Y          equ 8
J_OFF_LARGURA    equ 12
J_OFF_ALTURA     equ 16
J_OFF_TIPO       equ 20
J_OFF_FLAGS      equ 24   ; bit0=drag, bit1=btn_sim_press, bit2=btn_nao_press, bit3=btn_close_press
J_OFF_DRAG_DX    equ 28
J_OFF_DRAG_DY    equ 32
J_OFF_RES1       equ 36
J_OFF_RES2       equ 40
J_OFF_RES3       equ 44

; Tipos
JANELA_TIPO_SAIDA equ 1
JANELA_TIPO_DESLIGAR equ 2
JANELA_TIPO_TERMINAL equ 3
JANELA_TIPO_INSTALADOR equ 4

; Cores
JANELA_COR_FUNDO      equ 0x00C0C0C0
JANELA_COR_TITULO     equ 0x00400080
JANELA_COR_TITULO_TXT equ 0x00FFFFFF
JANELA_COR_CLARA      equ 0x00FFFFFF
JANELA_COR_CINZA      equ 0x00DFDFDF
JANELA_COR_ESCURA     equ 0x00808080
JANELA_COR_PRETA      equ 0x00000000
JANELA_COR_TEXTO      equ 0x00000000

janelas: times (JANELA_MAX * JANELA_TAM) db 0
janela_foco: dd 0xFFFFFFFF      ; índice da janela em foco (-1 = nenhuma)
janela_arrastando: db 0
janela_pad: db 0,0,0

; Estado do arrasto por contorno (Windows 95)
janela_drag_idx: dd 0xFFFFFFFF
janela_drag_outline_x: dd 0
janela_drag_outline_y: dd 0
janela_drag_w: dd 0
janela_drag_h: dd 0
janela_drag_ativo: db 0
janela_drag_pad2: db 0,0,0

; Buffers para salvar pixels sob o contorno (1px)
; máximo 640x400
JANELA_OUTLINE_MAX_W equ 640
JANELA_OUTLINE_MAX_H equ 400
janela_outline_top:    times JANELA_OUTLINE_MAX_W dd 0
janela_outline_bottom: times JANELA_OUTLINE_MAX_W dd 0
janela_outline_left:   times JANELA_OUTLINE_MAX_H dd 0
janela_outline_right:  times JANELA_OUTLINE_MAX_H dd 0

; Strings
janela_titulo_saida: db 'Sair do MailOS Beta', 0
janela_titulo_desligar: db 'Desligar o MailOS Beta', 0
janela_titulo_terminal: db 'Terminal - MailOS Beta', 0
janela_titulo_instalador: db 'Instalador - MailOS Beta', 0
janela_msg_saida1:   db 'Deseja realmente sair do MailOS Beta?', 0
janela_msg_saida2:   db '', 0
janela_btn_sim:      db 'Sim', 0
janela_btn_nao:      db 'Nao', 0

; ------------------------------------------------------------
; janela_ptr
; Entrada: EAX = índice
; Saída: RSI = ponteiro
; ------------------------------------------------------------
janela_ptr:
    push rax
    push rdx
    mov edx, JANELA_TAM
    mul edx
    lea rsi, [rel janelas]
    add rsi, rax
    pop rdx
    pop rax
    ret

; ------------------------------------------------------------
; janelas_inicializar
; ------------------------------------------------------------
janelas_inicializar:
    push rax
    push rcx
    push rdi
    lea rdi, [rel janelas]
    mov rcx, (JANELA_MAX * JANELA_TAM)
    xor al, al
    rep stosb
    mov dword [janela_foco], 0xFFFFFFFF
    mov byte [janela_arrastando], 0
    pop rdi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; janela_obter_slot_livre
; Saída: EAX = índice ou -1
; ------------------------------------------------------------
janela_obter_slot_livre:
    push rcx
    push rsi
    xor ecx, ecx
.loop:
    cmp ecx, JANELA_MAX
    jae .nenhum
    mov eax, ecx
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .achou
    inc ecx
    jmp .loop
.achou:
    mov eax, ecx
    pop rsi
    pop rcx
    ret
.nenhum:
    mov eax, 0xFFFFFFFF
    pop rsi
    pop rcx
    ret

; ------------------------------------------------------------
; janela_trazer_para_frente
; Entrada: EAX = índice
; ------------------------------------------------------------
janela_trazer_para_frente:
    push rbx
    mov [janela_foco], eax
    pop rbx
    ret

; ------------------------------------------------------------
; janela_ha_aberta
; Saída: AL=1 se existe alguma ativa
; ------------------------------------------------------------
janela_ha_aberta:
    push rcx
    push rsi
    xor ecx, ecx
.loop:
    cmp ecx, JANELA_MAX
    jae .nao
    mov eax, ecx
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    jne .sim
    inc ecx
    jmp .loop
.sim:
    mov al, 1
    pop rsi
    pop rcx
    ret
.nao:
    xor al, al
    pop rsi
    pop rcx
    ret

; ------------------------------------------------------------
; janela_obter_por_tipo
; Entrada: EAX = tipo
; Saída: EAX = índice ou -1
; ------------------------------------------------------------
janela_obter_por_tipo:
    push rcx
    push rsi
    push rbx
    mov ebx, eax
    xor ecx, ecx
.loop:
    cmp ecx, JANELA_MAX
    jae .nao
    mov eax, ecx
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .prox
    cmp dword [rsi + J_OFF_TIPO], ebx
    je .achou
.prox:
    inc ecx
    jmp .loop
.achou:
    mov eax, ecx
    pop rbx
    pop rsi
    pop rcx
    ret
.nao:
    mov eax, 0xFFFFFFFF
    pop rbx
    pop rsi
    pop rcx
    ret

; ------------------------------------------------------------
; janela_fechar
; Entrada: EAX = índice
; ------------------------------------------------------------
janela_fechar:
    push rsi
    call janela_ptr
    mov dword [rsi + J_OFF_ATIVA], 0
    mov dword [rsi + J_OFF_FLAGS], 0
    mov byte [janela_arrastando], 0
    ; ajustar foco para alguma janela ativa (a última encontrada)
    mov dword [janela_foco], 0xFFFFFFFF
    pop rsi
    push rcx
    push rsi
    xor ecx, ecx
.floop:
    cmp ecx, JANELA_MAX
    jae .fdone
    mov eax, ecx
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .fnext
    mov [janela_foco], ecx
.fnext:
    inc ecx
    jmp .floop
.fdone:
    pop rsi
    pop rcx
    ret

; ------------------------------------------------------------
; janela_criar
; Entrada:
;   EAX = tipo
;   EBX = x
;   ECX = y
;   EDX = largura
;   R8D = altura
; Saída:
;   EAX = índice ou -1
; ------------------------------------------------------------
janela_criar:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    mov r9d, eax        ; tipo
    mov r10d, ebx       ; x
    mov r11d, ecx       ; y
    mov edi, edx        ; largura
    ; r8d = altura

    call janela_obter_slot_livre
    cmp eax, 0xFFFFFFFF
    je .fim

    mov ecx, eax        ; indice
    call janela_ptr
    mov dword [rsi + J_OFF_ATIVA], 1
    mov [rsi + J_OFF_X], r10d
    mov [rsi + J_OFF_Y], r11d
    mov [rsi + J_OFF_LARGURA], edi
    mov [rsi + J_OFF_ALTURA], r8d
    mov [rsi + J_OFF_TIPO], r9d
    mov dword [rsi + J_OFF_FLAGS], 0
    mov dword [rsi + J_OFF_DRAG_DX], 0
    mov dword [rsi + J_OFF_DRAG_DY], 0
    mov eax, ecx
    mov [janela_foco], eax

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
    ret

; ------------------------------------------------------------
; janela_desenhar_borda_3d
; Moldura 3D elevada (externa)
; Entrada: EAX=x, EBX=y, ECX=largura, EDX=altura
; ------------------------------------------------------------
janela_desenhar_borda_3d:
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

    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx

    ; topo claro
    mov edi, JANELA_COR_CINZA
    mov eax, r9d
    mov ebx, 1
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    ; esquerda clara
    mov edi, JANELA_COR_CINZA
    mov eax, r9d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    ; topo branco interno
    mov edi, JANELA_COR_CLARA
    mov eax, r9d
    add eax, 1
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 2
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    ; esquerda branca interna
    mov edi, JANELA_COR_CLARA
    mov eax, r9d
    add eax, 1
    mov ebx, r11d
    sub ebx, 2
    mov ecx, 1
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    ; base preta
    mov edi, JANELA_COR_PRETA
    mov eax, r9d
    add eax, r11d
    sub eax, 1
    mov ebx, 1
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    ; direita preta
    mov edi, JANELA_COR_PRETA
    mov eax, r9d
    mov ebx, r11d
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 1
    call barra_tarefas_preencher_retangulo
    ; base escura interna
    mov edi, JANELA_COR_ESCURA
    mov eax, r9d
    add eax, r11d
    sub eax, 2
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    ; direita escura interna
    mov edi, JANELA_COR_ESCURA
    mov eax, r9d
    add eax, 1
    mov ebx, r11d
    sub ebx, 2
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 2
    call barra_tarefas_preencher_retangulo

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
; janela_desenhar_botao_pequeno
; Desenha botão (fechar/Sim/Nao) com relevo.
; Entrada:
;   EAX=x, EBX=y, ECX=largura, EDX=altura
;   R8B=pressionado (0/1)
; ------------------------------------------------------------
janela_desenhar_botao_pequeno:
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

    mov r9d, eax
    mov r10d, ebx
    mov r11d, ecx
    mov esi, edx

    ; fundo
    mov edi, JANELA_COR_FUNDO
    mov eax, r10d
    mov ebx, esi
    mov ecx, r11d
    mov edx, r9d
    call barra_tarefas_preencher_retangulo

    cmp r8b, 0
    jne .press

    ; normal
    mov edi, JANELA_COR_CLARA
    mov eax, r10d
    mov ebx, 1
    mov ecx, r11d
    mov edx, r9d
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_CLARA
    mov eax, r10d
    mov ebx, esi
    mov ecx, 1
    mov edx, r9d
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_PRETA
    mov eax, r10d
    add eax, esi
    sub eax, 1
    mov ebx, 1
    mov ecx, r11d
    mov edx, r9d
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_PRETA
    mov eax, r10d
    mov ebx, esi
    mov ecx, 1
    mov edx, r9d
    add edx, r11d
    sub edx, 1
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_ESCURA
    mov eax, r10d
    add eax, esi
    sub eax, 2
    mov ebx, 1
    mov ecx, r11d
    sub ecx, 1
    mov edx, r9d
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_ESCURA
    mov eax, r10d
    add eax, 1
    mov ebx, esi
    sub ebx, 2
    mov ecx, 1
    mov edx, r9d
    add edx, r11d
    sub edx, 2
    call barra_tarefas_preencher_retangulo
    jmp .fim

.press:
    mov edi, JANELA_COR_PRETA
    mov eax, r10d
    mov ebx, 1
    mov ecx, r11d
    mov edx, r9d
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_PRETA
    mov eax, r10d
    mov ebx, esi
    mov ecx, 1
    mov edx, r9d
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_ESCURA
    mov eax, r10d
    add eax, 1
    mov ebx, 1
    mov ecx, r11d
    sub ecx, 2
    mov edx, r9d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_ESCURA
    mov eax, r10d
    add eax, 1
    mov ebx, esi
    sub ebx, 2
    mov ecx, 1
    mov edx, r9d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_CLARA
    mov eax, r10d
    add eax, esi
    sub eax, 1
    mov ebx, 1
    mov ecx, r11d
    mov edx, r9d
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_CLARA
    mov eax, r10d
    mov ebx, esi
    mov ecx, 1
    mov edx, r9d
    add edx, r11d
    sub edx, 1
    call barra_tarefas_preencher_retangulo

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
; janela_desenhar_texto
; Desenha string zero-terminada (ASCII) usando fonte do sistema.
; Entrada: RSI=ptr, EDI=x, R9D=y, EBX=cor, ECX=bg
; ------------------------------------------------------------
janela_desenhar_texto:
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
    push r14
    push r15

    mov r8, rsi
    mov r10d, edi
    mov r11d, r9d
    mov r12d, ebx
    mov r13d, ecx
    xor r14d, r14d
.loop:
    mov al, [r8 + r14]
    cmp al, 0
    je .fim
    push r8
    push r10
    push r11
    push r12
    push r13
    push r14
    mov edi, r10d
    mov esi, r11d
    mov ebx, r12d
    mov ecx, r13d
    call texto_desenhar_char
    mov edx, eax
    pop r14
    pop r13
    pop r12
    pop r11
    pop r10
    pop r8
    add r10d, edx
    inc r14d
    jmp .loop
.fim:
    pop r15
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
    pop rax
    ret

; ------------------------------------------------------------
; janela_desenhar_icone_info
; Desenha pequeno ícone informativo (violeta com 'i')
; Entrada: EDI=x, ESI=y
; ------------------------------------------------------------
janela_desenhar_icone_info:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push rsi
    push r8
    push r9
    push r10
    push r11

    mov r8d, edi
    mov r9d, esi

    ; caixa violeta 20x20
    mov edi, 0x006A00B0
    mov eax, r9d
    mov ebx, 20
    mov ecx, 20
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    ; borda clara/escura simples
    mov edi, 0x00FFFFFF
    mov eax, r9d
    mov ebx, 1
    mov ecx, 20
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00FFFFFF
    mov eax, r9d
    mov ebx, 20
    mov ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00280050
    mov eax, r9d
    add eax, 19
    mov ebx, 1
    mov ecx, 20
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, 0x00280050
    mov eax, r9d
    mov ebx, 20
    mov ecx, 1
    mov edx, r8d
    add edx, 19
    call barra_tarefas_preencher_retangulo

    ; "i" branco (ponto + haste)
    mov edi, 0x00FFFFFF
    ; ponto
    mov eax, r8d
    add eax, 9
    mov ebx, r9d
    add ebx, 5
    call desenho_colocar_pixel
    mov eax, r8d
    add eax, 10
    mov ebx, r9d
    add ebx, 5
    call desenho_colocar_pixel
    mov eax, r8d
    add eax, 9
    mov ebx, r9d
    add ebx, 6
    call desenho_colocar_pixel
    mov eax, r8d
    add eax, 10
    mov ebx, r9d
    add ebx, 6
    call desenho_colocar_pixel
    ; haste
    mov r10d, 0
.i_loop:
    cmp r10d, 7
    jae .i_done
    mov eax, r8d
    add eax, 9
    mov ebx, r9d
    add ebx, 8
    add ebx, r10d
    mov edi, 0x00FFFFFF
    call desenho_colocar_pixel
    mov eax, r8d
    add eax, 10
    mov ebx, r9d
    add ebx, 8
    add ebx, r10d
    mov edi, 0x00FFFFFF
    call desenho_colocar_pixel
    inc r10d
    jmp .i_loop
.i_done:
    ; base da haste
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 15
    mov ebx, 1
    mov ecx, 6
    mov edx, r8d
    add edx, 7
    call barra_tarefas_preencher_retangulo

    pop r11
    pop r10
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
; janela_desenhar
; Entrada: EAX = índice da janela
; ------------------------------------------------------------
janela_desenhar:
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
    push r14
    push r15

    mov r12d, eax
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .fim

    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov r13d, [rsi + J_OFF_TIPO]
    mov r14d, [rsi + J_OFF_FLAGS]

    ; fundo
    mov edi, JANELA_COR_FUNDO
    mov eax, r9d
    mov ebx, r11d
    mov ecx, r10d
    mov edx, r8d
    call barra_tarefas_preencher_retangulo

    ; borda 3D
    mov eax, r8d
    mov ebx, r9d
    mov ecx, r10d
    mov edx, r11d
    call janela_desenhar_borda_3d

    ; barra de título violeta
    mov edi, JANELA_COR_TITULO
    mov eax, r9d
    add eax, 2
    mov ebx, JANELA_TITULO_ALTURA
    mov ecx, r10d
    sub ecx, 4
    mov edx, r8d
    add edx, 2
    call barra_tarefas_preencher_retangulo

    ; título
    cmp r13d, JANELA_TIPO_DESLIGAR
    jne .titulo_nao_desligar
    lea rsi, [rel janela_titulo_desligar]
    jmp .titulo_ok
.titulo_nao_desligar:
    cmp r13d, JANELA_TIPO_TERMINAL
    jne .titulo_nao_terminal
    lea rsi, [rel janela_titulo_terminal]
    jmp .titulo_ok
.titulo_nao_terminal:
    cmp r13d, JANELA_TIPO_INSTALADOR
    jne .titulo_saida
    lea rsi, [rel janela_titulo_instalador]
    jmp .titulo_ok
.titulo_saida:
    lea rsi, [rel janela_titulo_saida]
.titulo_ok:
    mov edi, r8d
    add edi, 6
    mov eax, r9d
    add eax, 5
    mov r15d, eax           ; y texto
    mov r9d, r15d
    mov ebx, JANELA_COR_TITULO_TXT
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; botão fechar
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov r14d, [rsi + J_OFF_FLAGS]

    mov eax, r8d
    add eax, r10d
    sub eax, 20
    mov ebx, r9d
    add ebx, 4
    mov ecx, 16
    mov edx, 14
    mov r8b, 0
    test r14d, 8
    jz .close_norm
    mov r8b, 1
.close_norm:
    call janela_desenhar_botao_pequeno

    ; 'X' no botão fechar
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r14d, [rsi + J_OFF_FLAGS]
    mov edi, r8d
    add edi, r10d
    sub edi, 16
    mov esi, r9d
    add esi, 5
    test r14d, 8
    jz .xok
    add edi, 1
    add esi, 1
.xok:
    mov al, 'X'
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_char

    ; botões extras para terminal (min/max)
    mov eax, r12d
    call janela_ptr
    cmp dword [rsi + J_OFF_TIPO], JANELA_TIPO_TERMINAL
    jne .conteudo_por_tipo
    ; max
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov eax, r8d
    add eax, r10d
    sub eax, 38
    mov ebx, r9d
    add ebx, 4
    mov ecx, 16
    mov edx, 14
    xor r8b, r8b
    call janela_desenhar_botao_pequeno
    ; min
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov eax, r8d
    add eax, r10d
    sub eax, 56
    mov ebx, r9d
    add ebx, 4
    mov ecx, 16
    mov edx, 14
    xor r8b, r8b
    call janela_desenhar_botao_pequeno
    ; símbolo minimizar (_)
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, JANELA_COR_PRETA
    mov eax, r9d
    add eax, 14
    mov ebx, 1
    mov ecx, 6
    mov edx, r8d
    add edx, r10d
    sub edx, 52
    call barra_tarefas_preencher_retangulo
    ; símbolo maximizar (quadrado)
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, JANELA_COR_PRETA
    mov eax, r9d
    add eax, 7
    mov ebx, 1
    mov ecx, 8
    mov edx, r8d
    add edx, r10d
    sub edx, 34
    call barra_tarefas_preencher_retangulo
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, JANELA_COR_PRETA
    mov eax, r9d
    add eax, 14
    mov ebx, 1
    mov ecx, 8
    mov edx, r8d
    add edx, r10d
    sub edx, 34
    call barra_tarefas_preencher_retangulo
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, JANELA_COR_PRETA
    mov eax, r9d
    add eax, 7
    mov ebx, 8
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 34
    call barra_tarefas_preencher_retangulo
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, JANELA_COR_PRETA
    mov eax, r9d
    add eax, 7
    mov ebx, 8
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 27
    call barra_tarefas_preencher_retangulo

.conteudo_por_tipo:
    ; conteúdo por tipo
    mov eax, r12d
    call janela_ptr
    mov eax, [rsi + J_OFF_TIPO]
    cmp eax, JANELA_TIPO_SAIDA
    jne .conteudo_desligar
    mov eax, r12d
    call app_saida_desenhar_conteudo
    jmp .fim
.conteudo_desligar:
    cmp eax, JANELA_TIPO_DESLIGAR
    jne .conteudo_terminal
    mov eax, r12d
    call app_desligar_desenhar_conteudo
    jmp .fim
.conteudo_terminal:
    cmp eax, JANELA_TIPO_TERMINAL
    jne .conteudo_instalador
    mov eax, r12d
    call terminal_janela_desenhar_conteudo
    jmp .fim
.conteudo_instalador:
    cmp eax, JANELA_TIPO_INSTALADOR
    jne .fim
    mov eax, r12d
    call app_instalador_desenhar_conteudo

.fim:
    pop r15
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
    pop rax
    ret

; ------------------------------------------------------------
; janela_desenhar_texto
; Desenha string zero-terminada (ASCII) usando fonte do sistema.
; Entrada: RSI=ptr, EDI=x, R9D=y, EBX=cor, ECX=bg
; ------------------------------------------------------------
; desktop_redesenhar
; Redesenha fundo, barra, iniciar, relógio, menu (se aberto) e janelas.
; (cursor deve ser tratado pelo chamador)
; ------------------------------------------------------------
desktop_redesenhar:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    mov edi, COR_FUNDO_INTERFACE
    call desenho_preencher_tela

    ; janelas primeiro
    call janelas_desenhar_todas

    ; barra por cima das janelas (janelas passam por baixo, mas não sobrepõem)
    call barra_tarefas_desenhar
    call iniciar_botao_desenhar

    ; redesenhar relógio (sem lógica de cursor do relogio_atualizar)
    call relogio_ler_hora_minuto
    mov bh, ah
    mov bl, al
    mov [relogio_ultima_hora], bh
    mov [relogio_ultimo_minuto], bl
    mov ah, bh
    mov al, bl
    call relogio_formatar
    call relogio_desenhar

    ; menu iniciar se aberto (acima da barra/janelas)
    cmp byte [menu_iniciar_aberto], 0
    je .sem_menu
    call menu_iniciar_desenhar
.sem_menu:

    ; tooltip do relógio (se visível)
    call relogio_tooltip_redesenhar_se_visivel

    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; desktop_redesenhar_rapido
; Igual ao desktop_redesenhar, mas sem limpar o fundo (menos flicker).
; Usar quando janelas não mudaram de posição/tamanho (ex: troca de foco).
; ------------------------------------------------------------
desktop_redesenhar_rapido:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    ; janelas primeiro
    call janelas_desenhar_todas

    ; barra por cima das janelas
    call barra_tarefas_desenhar
    call iniciar_botao_desenhar

    ; redesenhar relógio
    call relogio_ler_hora_minuto
    mov bh, ah
    mov bl, al
    mov [relogio_ultima_hora], bh
    mov [relogio_ultimo_minuto], bl
    mov ah, bh
    mov al, bl
    call relogio_formatar
    call relogio_desenhar

    ; menu iniciar se aberto
    cmp byte [menu_iniciar_aberto], 0
    je .sem_menu_rapido
    call menu_iniciar_desenhar
.sem_menu_rapido:

    ; tooltip do relógio (se visível)
    call relogio_tooltip_redesenhar_se_visivel

    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; janelas_desenhar_todas
; Desenha todas as janelas ativas (foco por último)
; ------------------------------------------------------------
janelas_desenhar_todas:
    push rax
    push rbx
    push rcx
    push rsi

    ; desenhar não-foco primeiro
    xor ecx, ecx
.loop:
    cmp ecx, JANELA_MAX
    jae .foco
    cmp ecx, [janela_foco]
    je .next
    mov eax, ecx
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .next
    mov eax, ecx
    call janela_desenhar
.next:
    inc ecx
    jmp .loop

.foco:
    mov eax, [janela_foco]
    cmp eax, 0xFFFFFFFF
    je .fim
    mov ecx, eax
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .fim
    mov eax, [janela_foco]
    call janela_desenhar

.fim:
    pop rsi
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; janela_outline_capturar
; Entrada: EAX=x, EBX=y, ECX=w, EDX=h
; ------------------------------------------------------------
janela_outline_capturar:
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

    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx

    ; topo
    xor r12d, r12d
.cap_top:
    cmp r12d, r10d
    jae .cap_bottom
    cmp r12d, JANELA_OUTLINE_MAX_W
    jae .cap_bottom
    mov eax, r8d
    add eax, r12d
    mov ebx, r9d
    call desenho_ler_pixel
    lea rdi, [rel janela_outline_top]
    mov [rdi + r12*4], eax
    inc r12d
    jmp .cap_top

.cap_bottom:
    xor r12d, r12d
    mov r13d, r9d
    add r13d, r11d
    sub r13d, 1
.cap_bottom_loop:
    cmp r12d, r10d
    jae .cap_left
    cmp r12d, JANELA_OUTLINE_MAX_W
    jae .cap_left
    mov eax, r8d
    add eax, r12d
    mov ebx, r13d
    ; não capturar/restaurar sobre a barra de tarefas
    mov edi, [fb_info + 16]
    sub edi, BARRA_TAREFAS_ALTURA
    cmp ebx, edi
    jae .cap_bottom_skip
    call desenho_ler_pixel
    lea rdi, [rel janela_outline_bottom]
    mov [rdi + r12*4], eax
.cap_bottom_skip:
    inc r12d
    jmp .cap_bottom_loop

.cap_left:
    xor r12d, r12d
.cap_left_loop:
    cmp r12d, r11d
    jae .cap_right
    cmp r12d, JANELA_OUTLINE_MAX_H
    jae .cap_right
    mov eax, r8d
    mov ebx, r9d
    add ebx, r12d
    mov edi, [fb_info + 16]
    sub edi, BARRA_TAREFAS_ALTURA
    cmp ebx, edi
    jae .cap_left_skip
    call desenho_ler_pixel
    lea rdi, [rel janela_outline_left]
    mov [rdi + r12*4], eax
.cap_left_skip:
    inc r12d
    jmp .cap_left_loop

.cap_right:
    xor r12d, r12d
    mov r13d, r8d
    add r13d, r10d
    sub r13d, 1
.cap_right_loop:
    cmp r12d, r11d
    jae .fim
    cmp r12d, JANELA_OUTLINE_MAX_H
    jae .fim
    mov eax, r13d
    mov ebx, r9d
    add ebx, r12d
    mov edi, [fb_info + 16]
    sub edi, BARRA_TAREFAS_ALTURA
    cmp ebx, edi
    jae .cap_right_skip
    call desenho_ler_pixel
    lea rdi, [rel janela_outline_right]
    mov [rdi + r12*4], eax
.cap_right_skip:
    inc r12d
    jmp .cap_right_loop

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
; janela_outline_restaurar
; Entrada: EAX=x, EBX=y, ECX=w, EDX=h
; ------------------------------------------------------------
janela_outline_restaurar:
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

    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx

    ; topo
    xor r12d, r12d
.res_top:
    cmp r12d, r10d
    jae .res_bottom
    cmp r12d, JANELA_OUTLINE_MAX_W
    jae .res_bottom
    lea rsi, [rel janela_outline_top]
    mov edi, [rsi + r12*4]
    mov eax, r8d
    add eax, r12d
    mov ebx, r9d
    call desenho_colocar_pixel
    inc r12d
    jmp .res_top

.res_bottom:
    xor r12d, r12d
    mov r13d, r9d
    add r13d, r11d
    sub r13d, 1
.res_bottom_loop:
    cmp r12d, r10d
    jae .res_left
    cmp r12d, JANELA_OUTLINE_MAX_W
    jae .res_left
    mov eax, r8d
    add eax, r12d
    mov ebx, r13d
    ; não restaurar sobre a barra de tarefas
    mov edi, [fb_info + 16]
    sub edi, BARRA_TAREFAS_ALTURA
    cmp ebx, edi
    jae .res_bottom_skip
    lea rsi, [rel janela_outline_bottom]
    mov edi, [rsi + r12*4]
    call desenho_colocar_pixel
.res_bottom_skip:
    inc r12d
    jmp .res_bottom_loop

.res_left:
    xor r12d, r12d
.res_left_loop:
    cmp r12d, r11d
    jae .res_right
    cmp r12d, JANELA_OUTLINE_MAX_H
    jae .res_right
    mov eax, r8d
    mov ebx, r9d
    add ebx, r12d
    mov edi, [fb_info + 16]
    sub edi, BARRA_TAREFAS_ALTURA
    cmp ebx, edi
    jae .res_left_skip
    lea rsi, [rel janela_outline_left]
    mov edi, [rsi + r12*4]
    call desenho_colocar_pixel
.res_left_skip:
    inc r12d
    jmp .res_left_loop

.res_right:
    xor r12d, r12d
    mov r13d, r8d
    add r13d, r10d
    sub r13d, 1
.res_right_loop:
    cmp r12d, r11d
    jae .fim
    cmp r12d, JANELA_OUTLINE_MAX_H
    jae .fim
    mov eax, r13d
    mov ebx, r9d
    add ebx, r12d
    mov edi, [fb_info + 16]
    sub edi, BARRA_TAREFAS_ALTURA
    cmp ebx, edi
    jae .res_right_skip
    lea rsi, [rel janela_outline_right]
    mov edi, [rsi + r12*4]
    call desenho_colocar_pixel
.res_right_skip:
    inc r12d
    jmp .res_right_loop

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
; janela_outline_desenhar
; Desenha contorno pontilhado (1px) sem preenchimento.
; Entrada: EAX=x, EBX=y, ECX=w, EDX=h
; ------------------------------------------------------------
janela_outline_desenhar:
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

    mov r8d, eax
    mov r9d, ebx
    mov r10d, ecx
    mov r11d, edx

    ; topo
    xor r12d, r12d
.top:
    cmp r12d, r10d
    jae .bottom
    test r12d, 1
    jnz .top_skip
    mov eax, r8d
    add eax, r12d
    mov ebx, r9d
    mov edi, 0x00000000
    call desenho_colocar_pixel
.top_skip:
    inc r12d
    jmp .top

.bottom:
    xor r12d, r12d
    mov r13d, r9d
    add r13d, r11d
    sub r13d, 1
.bottom_loop:
    cmp r12d, r10d
    jae .left
    test r12d, 1
    jnz .bottom_skip
    mov eax, r8d
    add eax, r12d
    mov ebx, r13d
    ; não desenhar sobre a barra de tarefas
    mov edi, [fb_info + 16]
    sub edi, BARRA_TAREFAS_ALTURA
    cmp ebx, edi
    jae .bottom_skip
    mov edi, 0x00000000
    call desenho_colocar_pixel
.bottom_skip:
    inc r12d
    jmp .bottom_loop

.left:
    xor r12d, r12d
.left_loop:
    cmp r12d, r11d
    jae .right
    test r12d, 1
    jnz .left_skip
    mov eax, r8d
    mov ebx, r9d
    add ebx, r12d
    ; não desenhar sobre a barra de tarefas
    mov edi, [fb_info + 16]
    sub edi, BARRA_TAREFAS_ALTURA
    cmp ebx, edi
    jae .left_skip
    mov edi, 0x00000000
    call desenho_colocar_pixel
.left_skip:
    inc r12d
    jmp .left_loop

.right:
    xor r12d, r12d
    mov r13d, r8d
    add r13d, r10d
    sub r13d, 1
.right_loop:
    cmp r12d, r11d
    jae .fim
    test r12d, 1
    jnz .right_skip
    mov eax, r13d
    mov ebx, r9d
    add ebx, r12d
    ; não desenhar sobre a barra de tarefas
    mov edi, [fb_info + 16]
    sub edi, BARRA_TAREFAS_ALTURA
    cmp ebx, edi
    jae .right_skip
    mov edi, 0x00000000
    call desenho_colocar_pixel
.right_skip:
    inc r12d
    jmp .right_loop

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
; janela_drag_cancelar_se_ativo
; Restaura contorno se um arrasto por contorno estiver ativo.
; ------------------------------------------------------------
janela_drag_cancelar_se_ativo:
    push rax
    push rbx
    push rcx
    push rdx
    cmp byte [janela_drag_ativo], 0
    je .fim
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_restaurar
    mov byte [janela_drag_ativo], 0
    mov byte [janela_arrastando], 0
    mov dword [janela_drag_idx], 0xFFFFFFFF
.fim:
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; janela_escurecer_tela
; Escurece toda a tela (efeito semitransparente simples, 50%).
; ------------------------------------------------------------
janela_escurecer_tela:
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

    mov rdi, [fb_info + 0]
    mov eax, [fb_info + 16]
    mov edx, [fb_info + 8]
    imul rax, rdx
    mov rcx, rax                ; bytes totais

    movzx eax, byte [fb_info + 20]
    cmp al, 24
    je .bpp24

    ; 32bpp
    shr rcx, 2
    mov r8d, 0x007F7F7F
.loop32:
    cmp rcx, 0
    je .fim
    mov eax, [rdi]
    and eax, 0x00FFFFFF
    shr eax, 1
    and eax, r8d
    mov [rdi], eax
    add rdi, 4
    dec rcx
    jmp .loop32

.bpp24:
    xor rbx, rbx
.loop24:
    cmp rbx, rcx
    jae .fim
    movzx eax, byte [rdi]
    shr eax, 1
    mov [rdi], al
    movzx eax, byte [rdi+1]
    shr eax, 1
    mov [rdi+1], al
    movzx eax, byte [rdi+2]
    shr eax, 1
    mov [rdi+2], al
    add rdi, 3
    add rbx, 3
    jmp .loop24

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
; janela_hit_titulo_generico
; EAX=mx EBX=my ECX=idx -> AL=1
; ------------------------------------------------------------
janela_hit_titulo_generico:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11
    mov r8d, eax
    mov r9d, ebx
    mov eax, ecx
    call janela_ptr
    mov r10d, [rsi + J_OFF_X]
    mov r11d, [rsi + J_OFF_Y]
    mov edx, [rsi + J_OFF_LARGURA]
    ; titulo: x+2 .. x+w-60, y+2 .. y+2+20
    mov eax, r10d
    add eax, 2
    cmp r8d, eax
    jb .nao
    mov eax, r10d
    add eax, edx
    sub eax, 60
    cmp r8d, eax
    jae .nao
    mov eax, r11d
    add eax, 2
    cmp r9d, eax
    jb .nao
    add eax, JANELA_TITULO_ALTURA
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
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

janela_hit_conteudo_generico:
    ; EAX=mx EBX=my ECX=idx -> AL=1 se dentro da janela
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11
    mov r8d, eax
    mov r9d, ebx
    mov eax, ecx
    call janela_ptr
    mov r10d, [rsi + J_OFF_X]
    mov r11d, [rsi + J_OFF_Y]
    mov ecx, [rsi + J_OFF_LARGURA]
    mov edx, [rsi + J_OFF_ALTURA]
    cmp r8d, r10d
    jb .nao
    lea eax, [r10d + ecx]
    cmp r8d, eax
    jae .nao
    cmp r9d, r11d
    jb .nao
    lea eax, [r11d + edx]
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
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; janela_arrasto_processar_global
; Continua/realiza arrasto por contorno para qualquer janela.
; Saída: AL=1 se consumiu
; ------------------------------------------------------------
janela_arrasto_processar_global:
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
    xor r12d, r12d
    cmp byte [janela_arrastando], 1
    jne .fim
    mov eax, [janela_drag_idx]
    cmp eax, 0xFFFFFFFF
    je .fim
    call janela_ptr
    cmp dword [rsi + J_OFF_ATIVA], 0
    je .cancelar

    mov al, [mouse_botoes]
    and al, 1
    cmp al, 1
    jne .soltar

    ; mover contorno
    mov eax, [mouse_x]
    sub eax, [rsi + J_OFF_DRAG_DX]
    mov ebx, [mouse_y]
    sub ebx, [rsi + J_OFF_DRAG_DY]
    cmp eax, 0
    jge .dx1
    xor eax, eax
.dx1:
    cmp ebx, 0
    jge .dy1
    xor ebx, ebx
.dy1:
    mov ecx, [fb_info + 8]
    sub ecx, 40
    cmp eax, ecx
    jle .dx2
    mov eax, ecx
.dx2:
    ; Permitir janela passar por baixo da barra, mas manter barra de título acima da barra
    mov ecx, [fb_info + 16]
    sub ecx, BARRA_TAREFAS_ALTURA
    sub ecx, JANELA_TITULO_ALTURA
    cmp ebx, ecx
    jle .dy2
    mov ebx, ecx
.dy2:
    cmp ebx, 0
    jge .dy2b
    xor ebx, ebx
.dy2b:
    cmp eax, [janela_drag_outline_x]
    jne .move
    cmp ebx, [janela_drag_outline_y]
    jne .move
    mov r12d, 1
    jmp .fim
.move:
    call cursor_ocultar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_restaurar
    mov eax, [mouse_x]
    mov r8d, eax
    mov eax, [janela_drag_idx]
    call janela_ptr
    sub r8d, [rsi + J_OFF_DRAG_DX]
    mov r9d, [mouse_y]
    sub r9d, [rsi + J_OFF_DRAG_DY]
    cmp r8d, 0
    jge .mx1
    xor r8d, r8d
.mx1:
    cmp r9d, 0
    jge .my1
    xor r9d, r9d
.my1:
    ; Permitir janela passar por baixo da barra, mas manter barra de título acima da barra
    mov ecx, [fb_info + 16]
    sub ecx, BARRA_TAREFAS_ALTURA
    sub ecx, JANELA_TITULO_ALTURA
    cmp r9d, ecx
    jle .my2
    mov r9d, ecx
.my2:
    cmp r9d, 0
    jge .my3
    xor r9d, r9d
.my3:
    mov [janela_drag_outline_x], r8d
    mov [janela_drag_outline_y], r9d
    mov eax, r8d
    mov ebx, r9d
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_capturar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov r12d, 1
    jmp .fim

.soltar:
    mov byte [janela_arrastando], 0
    cmp byte [janela_drag_ativo], 0
    je .sem_outline
    call cursor_ocultar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_restaurar
.sem_outline:
    mov eax, [janela_drag_idx]
    call janela_ptr
    ; salvar posição/tamanho antigos
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    ; aplicar nova posição
    mov eax, [janela_drag_outline_x]
    mov [rsi + J_OFF_X], eax
    mov eax, [janela_drag_outline_y]
    mov [rsi + J_OFF_Y], eax
    mov byte [janela_drag_ativo], 0
    mov dword [janela_drag_idx], 0xFFFFFFFF
    call cursor_ocultar
    ; limpar área antiga da janela com cor do fundo (evita ghost/pisca)
    mov edi, COR_FUNDO_INTERFACE
    mov eax, r9d        ; y
    mov ebx, r11d       ; altura
    mov ecx, r10d       ; largura
    mov edx, r8d        ; x
    call barra_tarefas_preencher_retangulo
    call desktop_redesenhar_rapido
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov r12d, 1
    jmp .fim

.cancelar:
    mov byte [janela_arrastando], 0
    mov byte [janela_drag_ativo], 0
    mov dword [janela_drag_idx], 0xFFFFFFFF

.fim:
    mov eax, r12d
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
