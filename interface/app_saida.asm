; ============================================================
; MailOS - Interface gráfica
; Aplicação: confirmação de saída (primeira janela do sistema)
; ============================================================

APP_SAIDA_LARGURA equ 360
APP_SAIDA_ALTURA  equ 150

app_saida_acao: db 0    ; 0=nada, 1=sim, 2=nao/cancelar
app_saida_pad:  db 0,0,0

; ------------------------------------------------------------
; app_saida_abrir
; Abre a janela de confirmação centralizada (se não existir).
; ------------------------------------------------------------
app_saida_abrir:
    push rax
    push rbx
    push rcx
    push rdx
    push r8

    mov eax, JANELA_TIPO_SAIDA
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    jne .ja_existe

    ; centralizar
    mov eax, [fb_info + 12]
    sub eax, APP_SAIDA_LARGURA
    shr eax, 1
    mov ebx, eax            ; x

    mov eax, [fb_info + 16]
    sub eax, BARRA_TAREFAS_ALTURA
    sub eax, APP_SAIDA_ALTURA
    shr eax, 1
    mov ecx, eax            ; y

    mov eax, JANELA_TIPO_SAIDA
    mov edx, APP_SAIDA_LARGURA
    mov r8d, APP_SAIDA_ALTURA
    call janela_criar
    mov byte [app_saida_acao], 0

.ja_existe:
    pop r8
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; app_saida_desenhar_conteudo
; Entrada: EAX = índice janela
; ------------------------------------------------------------
app_saida_desenhar_conteudo:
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
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov r14d, [rsi + J_OFF_FLAGS]

    ; Ícone informativo
    mov edi, r8d
    add edi, 20
    mov esi, r9d
    add esi, 45
    call janela_desenhar_icone_info

    ; Mensagem (exata)
    lea rsi, [rel janela_msg_saida1]
    mov edi, r8d
    add edi, 55
    mov r9d, [rsp + 24] ; errado, não usar
    ; recarregar r9d (y janela)
    mov eax, r12d
    call janela_ptr
    mov r9d, [rsi + J_OFF_Y]
    mov r8d, [rsi + J_OFF_X]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov r14d, [rsi + J_OFF_FLAGS]

    lea rsi, [rel janela_msg_saida1]
    mov edi, r8d
    add edi, 55
    mov eax, r9d
    add eax, 52
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; recarrega
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]

    lea rsi, [rel janela_msg_saida2]
    mov edi, r8d
    add edi, 55
    mov eax, r9d
    add eax, 70
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; Botões Sim / Nao
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov r14d, [rsi + J_OFF_FLAGS]

    ; Sim
    mov eax, r8d
    add eax, r10d
    sub eax, 190
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 40
    mov ecx, 75
    mov edx, 24
    mov r13d, eax           ; sim x
    mov r15d, ebx           ; sim y
    mov r8b, 0
    test r14d, 1            ; bit0 = sim press
    jz .sim_norm
    mov r8b, 1
.sim_norm:
    call janela_desenhar_botao_pequeno
    ; texto Sim
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov r14d, [rsi + J_OFF_FLAGS]
    mov edi, r8d
    add edi, r10d
    sub edi, 190
    add edi, 24
    mov eax, r9d
    add eax, r11d
    sub eax, 34
    mov r9d, eax
    test r14d, 1
    jz .sim_txt
    add edi, 1
    add r9d, 1
.sim_txt:
    lea rsi, [rel janela_btn_sim]
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; Nao
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov r14d, [rsi + J_OFF_FLAGS]

    mov eax, r8d
    add eax, r10d
    sub eax, 95
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 40
    mov ecx, 75
    mov edx, 24
    mov r8b, 0
    test r14d, 2            ; bit1 = nao press
    jz .nao_norm
    mov r8b, 1
.nao_norm:
    call janela_desenhar_botao_pequeno
    ; texto Nao
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov r14d, [rsi + J_OFF_FLAGS]
    mov edi, r8d
    add edi, r10d
    sub edi, 95
    add edi, 24
    mov eax, r9d
    add eax, r11d
    sub eax, 34
    mov r9d, eax
    test r14d, 2
    jz .nao_txt
    add edi, 1
    add r9d, 1
.nao_txt:
    lea rsi, [rel janela_btn_nao]
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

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
; app_saida_hit_botao
; Entrada: EAX=x mouse, EBX=y mouse, ECX=idx janela, EDX=qual (0=sim,1=nao,2=close,3=title)
; Saída: AL=1 se dentro
; ------------------------------------------------------------
app_saida_hit_botao:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    push r15

    mov r12d, eax   ; mx
    mov r13d, ebx   ; my
    mov r14d, edx   ; qual
    mov eax, ecx
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]

    cmp r14d, 2
    je .close
    cmp r14d, 3
    je .title
    cmp r14d, 0
    je .sim
    ; nao
    mov eax, r8d
    add eax, r10d
    sub eax, 95
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 40
    mov ecx, 75
    mov edx, 24
    jmp .test
.sim:
    mov eax, r8d
    add eax, r10d
    sub eax, 190
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 40
    mov ecx, 75
    mov edx, 24
    jmp .test
.close:
    mov eax, r8d
    add eax, r10d
    sub eax, 20
    mov ebx, r9d
    add ebx, 4
    mov ecx, 16
    mov edx, 14
    jmp .test
.title:
    mov eax, r8d
    add eax, 2
    mov ebx, r9d
    add ebx, 2
    mov ecx, r10d
    sub ecx, 4
    mov edx, JANELA_TITULO_ALTURA
    ; excluir área do botão fechar
    ; simplificação: se no botão fechar, não considera título
    ; (tratamos antes)
    jmp .test

.test:
    ; eax=x,ebx=y,ecx=w,edx=h
    mov r15d, eax
    cmp r12d, r15d
    jb .nao
    add r15d, ecx
    cmp r12d, r15d
    jae .nao
    mov r15d, ebx
    cmp r13d, r15d
    jb .nao
    add r15d, edx
    cmp r13d, r15d
    jae .nao
    mov al, 1
    jmp .fim
.nao:
    xor al, al
.fim:
    pop r15
    pop r14
    pop r13
    pop r12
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
; app_saida_processar_mouse
; Saída: AL = 1 se consumiu/precisa redraw, AH = ação (0 nada,1 sair,2 fechar)
; ------------------------------------------------------------
app_saida_processar_mouse:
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

    mov byte [app_saida_acao], 0
    xor r15d, r15d          ; resultado: 0 nada

    mov eax, JANELA_TIPO_SAIDA
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .fim
    mov r12d, eax           ; idx

    mov al, [mouse_botoes]
    and al, 1
    mov r13b, al            ; left now
    mov r14b, [iniciar_mouse_antes] ; reuse previous state tracked globally? not ideal
    ; usar estado anterior próprio
    ; vamos usar janela_arrastando e flags

    ; detectar borda por estado atual vs flags/arrasto
    ; simplificação: se botão pressionado e não arrastando e nenhum press flag -> mouse down
    ; se não pressionado e (arrastando ou press flag) -> mouse up
    cmp r13b, 1
    je .down
    jmp .up

.down:
    ; se já arrastando, mover apenas contorno (janela original imóvel)
    cmp byte [janela_arrastando], 1
    jne .down_novo
    mov eax, r12d
    call janela_ptr
    mov eax, [mouse_x]
    sub eax, [rsi + J_OFF_DRAG_DX]
    mov ebx, [mouse_y]
    sub ebx, [rsi + J_OFF_DRAG_DY]
    ; limites
    cmp eax, 0
    jge .xok1
    xor eax, eax
.xok1:
    cmp ebx, 0
    jge .yok1
    xor ebx, ebx
.yok1:
    mov ecx, [fb_info + 12]
    sub ecx, 40
    cmp eax, ecx
    jle .xok2
    mov eax, ecx
.xok2:
    mov ecx, [fb_info + 16]
    sub ecx, BARRA_TAREFAS_ALTURA
    sub ecx, 40
    cmp ebx, ecx
    jle .yok2
    mov ebx, ecx
.yok2:
    ; só atualiza se contorno mudou
    cmp eax, [janela_drag_outline_x]
    jne .mudou_pos
    cmp ebx, [janela_drag_outline_y]
    jne .mudou_pos
    xor r15d, r15d
    jmp .fim
.mudou_pos:
    mov r8d, eax            ; novo x
    mov r9d, ebx            ; novo y
    call cursor_ocultar
    ; restaurar contorno antigo
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_restaurar
    ; atualizar posição do contorno
    mov [janela_drag_outline_x], r8d
    mov [janela_drag_outline_y], r9d
    ; capturar e desenhar novo contorno
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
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
    xor r15d, r15d          ; sem redraw completo (evita flicker)
    jmp .fim

.down_novo:
    ; checar se algum flag já pressionado
    mov eax, r12d
    call janela_ptr
    mov eax, [rsi + J_OFF_FLAGS]
    test eax, 0xF
    jnz .fim            ; já está em estado pressionado

    ; botão fechar?
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 2
    call app_saida_hit_botao
    cmp al, 1
    jne .chk_sim
    mov eax, r12d
    call janela_ptr
    or dword [rsi + J_OFF_FLAGS], 8
    mov r15d, 1
    jmp .fim

.chk_sim:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 0
    call app_saida_hit_botao
    cmp al, 1
    jne .chk_nao
    mov eax, r12d
    call janela_ptr
    or dword [rsi + J_OFF_FLAGS], 1
    mov r15d, 1
    jmp .fim

.chk_nao:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 1
    call app_saida_hit_botao
    cmp al, 1
    jne .chk_title
    mov eax, r12d
    call janela_ptr
    or dword [rsi + J_OFF_FLAGS], 2
    mov r15d, 1
    jmp .fim

.chk_title:
    ; Janela de confirmação de saída é modal/fixa: não pode ser arrastada
    jmp .fim
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 3
    call app_saida_hit_botao
    cmp al, 1
    jne .fim
    ; iniciar arrasto por contorno (Win95): janela original fica imóvel
    mov eax, r12d
    call janela_ptr
    mov eax, [mouse_x]
    sub eax, [rsi + J_OFF_X]
    mov [rsi + J_OFF_DRAG_DX], eax
    mov eax, [mouse_y]
    sub eax, [rsi + J_OFF_Y]
    mov [rsi + J_OFF_DRAG_DY], eax

    mov eax, [rsi + J_OFF_X]
    mov [janela_drag_outline_x], eax
    mov eax, [rsi + J_OFF_Y]
    mov [janela_drag_outline_y], eax
    mov eax, [rsi + J_OFF_LARGURA]
    mov [janela_drag_w], eax
    mov eax, [rsi + J_OFF_ALTURA]
    mov [janela_drag_h], eax
    mov [janela_drag_idx], r12d
    ; se menu iniciar aberto, fechar antes de iniciar arrasto
    cmp byte [menu_iniciar_aberto], 0
    je .sem_menu_drag
    mov byte [iniciar_botao_estado], 0
    call menu_iniciar_fechar
.sem_menu_drag:
    mov byte [janela_drag_ativo], 1
    mov byte [janela_arrastando], 1

    ; desenhar contorno inicial (sem mover janela)
    call cursor_ocultar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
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

    mov eax, r12d
    mov [janela_foco], eax
    xor r15d, r15d          ; sem redraw completo
    jmp .fim

.up:
    cmp byte [janela_arrastando], 1
    jne .up_buttons
    ; finalizar arrasto: restaurar contorno e mover janela real
    mov byte [janela_arrastando], 0
    cmp byte [janela_drag_ativo], 0
    je .up_sem_outline
    call cursor_ocultar
    mov eax, [janela_drag_outline_x]
    mov ebx, [janela_drag_outline_y]
    mov ecx, [janela_drag_w]
    mov edx, [janela_drag_h]
    call janela_outline_restaurar
    ; mover janela real para posição final do contorno
    mov eax, r12d
    call janela_ptr
    mov eax, [janela_drag_outline_x]
    mov [rsi + J_OFF_X], eax
    mov eax, [janela_drag_outline_y]
    mov [rsi + J_OFF_Y], eax
    mov byte [janela_drag_ativo], 0
    mov dword [janela_drag_idx], 0xFFFFFFFF
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov r15d, 1
    jmp .fim
.up_sem_outline:
    mov r15d, 1
    jmp .fim

.up_buttons:
    mov eax, r12d
    call janela_ptr
    mov eax, [rsi + J_OFF_FLAGS]
    test eax, 0xF
    jz .fim

    ; close?
    test eax, 8
    jz .up_sim
    and dword [rsi + J_OFF_FLAGS], ~8
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 2
    call app_saida_hit_botao
    cmp al, 1
    jne .up_redraw
    mov byte [app_saida_acao], 2
    mov r15d, 1
    jmp .fim

.up_sim:
    test eax, 1
    jz .up_nao
    mov eax, r12d
    call janela_ptr
    and dword [rsi + J_OFF_FLAGS], ~1
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 0
    call app_saida_hit_botao
    cmp al, 1
    jne .up_redraw
    mov byte [app_saida_acao], 1
    mov r15d, 1
    jmp .fim

.up_nao:
    test eax, 2
    jz .up_redraw
    mov eax, r12d
    call janela_ptr
    and dword [rsi + J_OFF_FLAGS], ~2
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 1
    call app_saida_hit_botao
    cmp al, 1
    jne .up_redraw
    mov byte [app_saida_acao], 2
    mov r15d, 1
    jmp .fim

.up_redraw:
    mov r15d, 1

.fim:
    mov eax, r15d           ; AL=1 se redraw/consumiu
    mov ah, [app_saida_acao]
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
    ret

; ------------------------------------------------------------
; app_saida_redesenhar_modal
; Redesenha desktop com escurecimento e janela de confirmação por cima.
; (chamador controla cursor)
; ------------------------------------------------------------
app_saida_redesenhar_modal:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

    ; desktop normal
    mov edi, COR_FUNDO_INTERFACE
    call desenho_preencher_tela

    call barra_tarefas_desenhar
    call iniciar_botao_desenhar

    call relogio_ler_hora_minuto
    mov bh, ah
    mov bl, al
    mov [relogio_ultima_hora], bh
    mov [relogio_ultimo_minuto], bl
    mov ah, bh
    mov al, bl
    call relogio_formatar
    call relogio_desenhar

    cmp byte [menu_iniciar_aberto], 0
    je .sem_menu
    call menu_iniciar_desenhar
.sem_menu:

    ; desenhar outras janelas (se houver) antes do escurecimento? 
    ; mas confirmação deve ser modal e única em foco; manter simples
    call janelas_desenhar_todas

    ; escurecer tudo (fundo bloqueado)
    call janela_escurecer_tela

    ; redesenhar janela de confirmação nítida por cima
    mov eax, JANELA_TIPO_SAIDA
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .fim
    call janela_desenhar

.fim:
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
