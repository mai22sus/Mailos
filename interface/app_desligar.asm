; ============================================================
; MailOS - Interface gráfica
; Aplicação: confirmação de desligar/reiniciar (modal)
; ============================================================

APP_DESLIGAR_LARGURA equ 360
APP_DESLIGAR_ALTURA  equ 190

; opção selecionada: 0=desligar, 1=reiniciar
app_desligar_opcao: db 0
app_desligar_pad: db 0,0,0

app_desligar_msg: db 'O que deseja fazer?', 0
app_desligar_opt1: db 'Desligar o computador', 0
app_desligar_opt2: db 'Reiniciar o computador', 0

; ------------------------------------------------------------
; app_desligar_abrir
; ------------------------------------------------------------
app_desligar_abrir:
    push rax
    push rbx
    push rcx
    push rdx
    push r8

    mov eax, JANELA_TIPO_DESLIGAR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    jne .ja_existe

    ; centralizar
    mov eax, [fb_info + 12]
    sub eax, APP_DESLIGAR_LARGURA
    shr eax, 1
    mov ebx, eax

    mov eax, [fb_info + 16]
    sub eax, BARRA_TAREFAS_ALTURA
    sub eax, APP_DESLIGAR_ALTURA
    shr eax, 1
    mov ecx, eax

    mov eax, JANELA_TIPO_DESLIGAR
    mov edx, APP_DESLIGAR_LARGURA
    mov r8d, APP_DESLIGAR_ALTURA
    call janela_criar
    mov byte [app_desligar_opcao], 0 ; padrão: desligar

.ja_existe:
    pop r8
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; app_desligar_desenhar_radio
; Entrada: EAX=x, EBX=y, CL=selecionado (0/1)
; ------------------------------------------------------------
app_desligar_desenhar_radio:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push r8
    push r9
    push r10

    mov r8d, eax
    mov r9d, ebx
    mov r10b, cl

    ; caixa externa 12x12 (branca com borda escura estilo Win95)
    mov edi, 0x00FFFFFF
    mov eax, r9d
    mov ebx, 12
    mov ecx, 12
    mov edx, r8d
    call barra_tarefas_preencher_retangulo

    ; borda superior/esquerda escura
    mov edi, JANELA_COR_ESCURA
    mov eax, r9d
    mov ebx, 1
    mov ecx, 12
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_ESCURA
    mov eax, r9d
    mov ebx, 12
    mov ecx, 1
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    ; borda inferior/direita clara
    mov edi, JANELA_COR_CLARA
    mov eax, r9d
    add eax, 11
    mov ebx, 1
    mov ecx, 12
    mov edx, r8d
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_CLARA
    mov eax, r9d
    mov ebx, 12
    mov ecx, 1
    mov edx, r8d
    add edx, 11
    call barra_tarefas_preencher_retangulo
    ; borda interna preta/cinza
    mov edi, JANELA_COR_PRETA
    mov eax, r9d
    add eax, 1
    mov ebx, 1
    mov ecx, 10
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo
    mov edi, JANELA_COR_PRETA
    mov eax, r9d
    add eax, 1
    mov ebx, 10
    mov ecx, 1
    mov edx, r8d
    add edx, 1
    call barra_tarefas_preencher_retangulo

    cmp r10b, 0
    je .fim

    ; ponto interno (selecionado)
    mov edi, 0x00000000
    mov eax, r9d
    add eax, 4
    mov ebx, 4
    mov ecx, 4
    mov edx, r8d
    add edx, 4
    call barra_tarefas_preencher_retangulo

.fim:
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
; app_desligar_desenhar_conteudo
; Entrada: EAX = índice janela
; ------------------------------------------------------------
app_desligar_desenhar_conteudo:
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

    ; Ícone de computador no lado esquerdo
    mov edi, r8d
    add edi, 20
    mov esi, r9d
    add esi, 50
    call menu_iniciar_desenhar_icone_desligar

    ; Pergunta
    lea rsi, [rel app_desligar_msg]
    mov edx, 19
    mov edi, r8d
    add edi, 60
    mov eax, r9d
    add eax, 52
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string

    ; recarrega coords
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov r14d, [rsi + J_OFF_FLAGS]

    ; Radio 1 - Desligar
    mov eax, r8d
    add eax, 60
    mov ebx, r9d
    add ebx, 80
    mov cl, 0
    cmp byte [app_desligar_opcao], 0
    jne .r1n
    mov cl, 1
.r1n:
    call app_desligar_desenhar_radio

    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    lea rsi, [rel app_desligar_opt1]
    mov edx, 21
    mov edi, r8d
    add edi, 80
    mov eax, r9d
    add eax, 80
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string

    ; Radio 2 - Reiniciar
    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov eax, r8d
    add eax, 60
    mov ebx, r9d
    add ebx, 104
    mov cl, 0
    cmp byte [app_desligar_opcao], 1
    jne .r2n
    mov cl, 1
.r2n:
    call app_desligar_desenhar_radio

    mov eax, r12d
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    lea rsi, [rel app_desligar_opt2]
    mov edx, 22
    mov edi, r8d
    add edi, 80
    mov eax, r9d
    add eax, 104
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call texto_desenhar_string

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
    mov r8b, 0
    test r14d, 1
    jz .sim_norm
    mov r8b, 1
.sim_norm:
    call janela_desenhar_botao_pequeno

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
    test r14d, 2
    jz .nao_norm
    mov r8b, 1
.nao_norm:
    call janela_desenhar_botao_pequeno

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
; app_desligar_hit_botao
; Entrada: EAX=x mouse, EBX=y mouse, ECX=idx janela, EDX=qual (0=sim,1=nao,2=close)
; Saída: AL=1 se dentro
; ------------------------------------------------------------
app_desligar_hit_botao:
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

    mov r12d, eax
    mov r13d, ebx
    mov r14d, edx
    mov eax, ecx
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]

    cmp r14d, 2
    je .close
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

.test:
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
; app_desligar_hit_radio
; Entrada: EAX=x mouse, EBX=y mouse, ECX=idx janela, EDX=qual (0=opt1,1=opt2)
; Saída: AL=1 se dentro
; ------------------------------------------------------------
app_desligar_hit_radio:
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

    mov r12d, eax
    mov r13d, ebx
    mov r14d, edx
    mov eax, ecx
    call janela_ptr
    mov r8d,  [rsi + J_OFF_X]
    mov r9d,  [rsi + J_OFF_Y]

    mov eax, r8d
    add eax, 56
    mov ecx, 240            ; largura (radio + texto)
    mov edx, 20
    cmp r14d, 0
    je .opt1
    mov ebx, r9d
    add ebx, 100
    jmp .test
.opt1:
    mov ebx, r9d
    add ebx, 76

.test:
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
; app_desligar_processar_mouse
; Saída: AL=1 redraw, AH=acao (0 nada, 1 confirmar, 2 cancelar)
; ------------------------------------------------------------
app_desligar_processar_mouse:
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
    mov byte [app_saida_acao], 0   ; reutiliza campo de ação temporário

    mov eax, JANELA_TIPO_DESLIGAR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .fim
    mov r12d, eax

    mov al, [mouse_botoes]
    and al, 1
    mov r13b, al

    cmp r13b, 1
    je .down
    jmp .up

.down:
    ; se já tem flag pressionada, ignora
    mov eax, r12d
    call janela_ptr
    mov eax, [rsi + J_OFF_FLAGS]
    test eax, 0x1F
    jnz .fim

    ; close
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 2
    call app_desligar_hit_botao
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
    call app_desligar_hit_botao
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
    call app_desligar_hit_botao
    cmp al, 1
    jne .chk_radio1
    mov eax, r12d
    call janela_ptr
    or dword [rsi + J_OFF_FLAGS], 2
    mov r15d, 1
    jmp .fim

.chk_radio1:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    xor edx, edx
    call app_desligar_hit_radio
    cmp al, 1
    jne .chk_radio2
    mov eax, r12d
    call janela_ptr
    or dword [rsi + J_OFF_FLAGS], 16
    cmp byte [app_desligar_opcao], 0
    je .radio_sem_mudanca
    mov byte [app_desligar_opcao], 0
    mov r15d, 1
    jmp .fim

.chk_radio2:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 1
    call app_desligar_hit_radio
    cmp al, 1
    jne .fim
    mov eax, r12d
    call janela_ptr
    or dword [rsi + J_OFF_FLAGS], 16
    cmp byte [app_desligar_opcao], 1
    je .radio_sem_mudanca
    mov byte [app_desligar_opcao], 1
    mov r15d, 1
    jmp .fim

.radio_sem_mudanca:
    xor r15d, r15d
    jmp .fim

.up:
    mov eax, r12d
    call janela_ptr
    mov eax, [rsi + J_OFF_FLAGS]
    test eax, 0x1F
    jz .fim

    ; radio (consome clique)
    test eax, 16
    jz .up_close
    and dword [rsi + J_OFF_FLAGS], ~16
    xor r15d, r15d
    jmp .fim

.up_close:

    ; close
    test eax, 8
    jz .up_sim
    and dword [rsi + J_OFF_FLAGS], ~8
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 2
    call app_desligar_hit_botao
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
    call app_desligar_hit_botao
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
    call app_desligar_hit_botao
    cmp al, 1
    jne .up_redraw
    mov byte [app_saida_acao], 2
    mov r15d, 1
    jmp .fim

.up_redraw:
    mov r15d, 1

.fim:
    mov eax, r15d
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
; app_desligar_redesenhar_modal
; ------------------------------------------------------------
app_desligar_redesenhar_modal:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8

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

    call janelas_desenhar_todas
    call janela_escurecer_tela

    mov eax, JANELA_TIPO_DESLIGAR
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
