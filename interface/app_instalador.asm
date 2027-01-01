; ============================================================
; MailOS - Instalador em janela (GUI)
; ============================================================

INST_ESTADO_CONFIRMA equ 0
INST_ESTADO_OK       equ 1
INST_ESTADO_ERRO     equ 2

app_instalador_estado: db 0
app_instalador_pad: db 0,0,0
app_instalador_idx_cache: dd 0xFFFFFFFF
disco_info_inst: times 16 db 0

inst_txt_msg1: db 'Deseja instalar o MailOS no disco?', 0
inst_txt_msg2: db 'Isso vai formatar e gravar o sistema.', 0
inst_txt_ok:   db 'Instalacao concluida com sucesso.', 0
inst_txt_erro: db 'Erro ao instalar no disco.', 0
inst_txt_sim:  db 'Sim', 0
inst_txt_nao:  db 'Nao', 0
inst_txt_fechar: db 'OK', 0

app_instalador_abrir:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push r8

    ; se já aberto, restaura (se minimizada) ou traz para frente
    mov eax, JANELA_TIPO_INSTALADOR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .criar
    mov ebx, eax
    call janela_ptr
    cmp dword [rsi + J_OFF_MINIMIZADA], 0
    je .ja_visivel
    mov eax, ebx
    call janela_restaurar
    jmp .redesenha_existente
.ja_visivel:
    mov eax, ebx
    call janela_trazer_para_frente
.redesenha_existente:
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .fim

.criar:
    mov byte [app_instalador_estado], INST_ESTADO_CONFIRMA
    mov eax, JANELA_TIPO_INSTALADOR
    mov ebx, 140
    mov ecx, 120
    mov edx, 360
    mov r8d, 150
    call janela_criar
    cmp eax, 0xFFFFFFFF
    je .fim
    mov [app_instalador_idx_cache], eax
    call cursor_ocultar
    call desktop_redesenhar_rapido
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.fim:
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

app_instalador_desenhar_conteudo:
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

    mov r12d, eax
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]

    ; area interna
    mov edi, JANELA_COR_FUNDO
    mov eax, r9d
    add eax, JANELA_TITULO_ALTURA + 4
    mov ebx, r11d
    sub ebx, JANELA_TITULO_ALTURA + 8
    mov ecx, r10d
    sub ecx, 8
    mov edx, r8d
    add edx, 4
    call barra_tarefas_preencher_retangulo

    cmp byte [app_instalador_estado], INST_ESTADO_OK
    je .ok
    cmp byte [app_instalador_estado], INST_ESTADO_ERRO
    je .erro

    ; confirmação
    lea rsi, [rel inst_txt_msg1]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 40
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; recarrega coords
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel inst_txt_msg2]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 60
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; botões Sim / Nao
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    ; Sim
    mov eax, r8d
    add eax, 80
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 40
    mov ecx, 70
    mov edx, 24
    xor r8b, r8b
    call janela_desenhar_botao_pequeno
    ; Nao
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov eax, r8d
    add eax, 190
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 40
    mov ecx, 70
    mov edx, 24
    xor r8b, r8b
    call janela_desenhar_botao_pequeno

    ; textos botões
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    lea rsi, [rel inst_txt_sim]
    mov edi, r8d
    add edi, 104
    mov eax, r9d
    add eax, r11d
    sub eax, 34
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    lea rsi, [rel inst_txt_nao]
    mov edi, r8d
    add edi, 214
    mov eax, r9d
    add eax, r11d
    sub eax, 34
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .fim

.ok:
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel inst_txt_ok]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 55
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .botao_ok

.erro:
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel inst_txt_erro]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 55
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

.botao_ok:
    ; botão OK
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov eax, r8d
    add eax, 140
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 40
    mov ecx, 70
    mov edx, 24
    xor r8b, r8b
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    lea rsi, [rel inst_txt_fechar]
    mov edi, r8d
    add edi, 168
    mov eax, r9d
    add eax, r11d
    sub eax, 34
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

.fim:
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

app_instalador_hit_botao:
    ; EAX=mx EBX=my ECX=idx EDX=botao(0=sim/ok 1=nao)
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
    mov r12d, eax
    mov r13d, ebx
    mov r8d, edx
    mov eax, ecx
    call janela_ptr
    mov r9d, [rsi + J_OFF_X]
    mov r10d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    ; default Y
    mov eax, r10d
    add eax, r11d
    sub eax, 40
    mov ebx, eax
    mov ecx, 70
    mov edx, 24
    cmp byte [app_instalador_estado], INST_ESTADO_CONFIRMA
    je .conf
    ; estado ok/erro: só botão OK em x=140
    cmp r8d, 0
    jne .nao
    mov eax, r9d
    add eax, 140
    jmp .test
.conf:
    cmp r8d, 0
    jne .btn_nao
    mov eax, r9d
    add eax, 80
    jmp .test
.btn_nao:
    mov eax, r9d
    add eax, 190
.test:
    cmp r12d, eax
    jb .nao
    mov esi, eax
    add esi, ecx
    cmp r12d, esi
    jae .nao
    cmp r13d, ebx
    jb .nao
    mov esi, ebx
    add esi, edx
    cmp r13d, esi
    jae .nao
    mov al, 1
    jmp .fim
.nao:
    xor al, al
.fim:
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

app_instalador_processar_mouse:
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

    xor r15d, r15d
    mov byte [app_instalador_acao_tmp], 0

    mov eax, JANELA_TIPO_INSTALADOR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .fim
    mov r12d, eax

    mov al, [mouse_botoes]
    and al, 1
    cmp al, 1
    jne .fim

    ; close?
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call terminal_janela_hit_close
    cmp al, 1
    jne .chk_titulo
    mov byte [app_instalador_acao_tmp], 2
    mov r15d, 1
    jmp .fim

.chk_titulo:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call janela_hit_titulo_generico
    cmp al, 1
    jne .chk_botoes
    ; iniciar drag por contorno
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
    mov eax, r12d
    call janela_trazer_para_frente
    call cursor_ocultar
    call desktop_redesenhar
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
    mov r15d, 1
    jmp .fim

.chk_botoes:
    cmp byte [app_instalador_estado], INST_ESTADO_CONFIRMA
    jne .estado_ok
    ; Sim
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    xor edx, edx
    call app_instalador_hit_botao
    cmp al, 1
    jne .chk_nao
    ; executar instalação
    call app_instalador_executar
    mov r15d, 1
    jmp .fim
.chk_nao:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 1
    call app_instalador_hit_botao
    cmp al, 1
    jne .focus
    mov byte [app_instalador_acao_tmp], 2
    mov r15d, 1
    jmp .fim

.estado_ok:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    xor edx, edx
    call app_instalador_hit_botao
    cmp al, 1
    jne .focus
    mov byte [app_instalador_acao_tmp], 2
    mov r15d, 1
    jmp .fim

.focus:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call janela_hit_conteudo_generico
    cmp al, 1
    jne .fim
    mov eax, r12d
    cmp eax, [janela_foco]
    je .ja_foco
    call janela_trazer_para_frente
    call cursor_ocultar
    call desktop_redesenhar_rapido
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov r15d, 1
    jmp .fim
.ja_foco:
    mov r15d, 1

.fim:
    mov eax, r15d
    mov ah, [app_instalador_acao_tmp]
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

app_instalador_executar:
    push rax
    push rbx
    ; checa disco
    mov rax, SYS_DISCO_INFO
    mov rbx, disco_info_inst
    int 0x80
    cmp byte [disco_info_inst], 1
    jne .erro
    mov rax, SYS_INSTALAR_SISTEMA_DISCO
    int 0x80
    cmp rax, 0
    jne .erro
    mov byte [app_instalador_estado], INST_ESTADO_OK
    jmp .redraw
.erro:
    mov byte [app_instalador_estado], INST_ESTADO_ERRO
.redraw:
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    pop rbx
    pop rax
    ret

app_instalador_fechar:
    push rax
    mov eax, JANELA_TIPO_INSTALADOR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .fim
    call janela_fechar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.fim:
    pop rax
    ret

app_instalador_acao_tmp: db 0
