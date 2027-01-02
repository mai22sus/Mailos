; ============================================================
; MailOS - Gerenciador PAC (GUI, Win95)
; Programa gráfico independente (módulo da interface)
; Só deve ser aberto em instalação persistente em disco.
; ============================================================

PAC_GUI_ESTADO_OK      equ 0
PAC_GUI_ESTADO_RAM     equ 1

PAC_TAB_DISPONIVEIS    equ 0
PAC_TAB_INSTALADOS     equ 1
PAC_TAB_DOWNLOADS      equ 2
PAC_TAB_PENDENTES      equ 3
PAC_TAB_HISTORICO      equ 4

app_pac_estado:         db 0
app_pac_tab:            db 0
app_pac_selecao:        db 0
app_pac_status:         db 0      ; 0=pronto,1=atualizando,2=baixado,3=pendente,4=erro
app_pac_idx_cache:      dd 0xFFFFFFFF
app_pac_baixado:        db 0
app_pac_pendente:       db 0
app_pac_instalado:      db 1
app_pac_lista_carregada: db 0
app_pac_btn_press:      db 0      ; 0=none,1=atualizar,2=baixar,3=instalar,4=fechar
app_pac_item_sistema:   db 1      ; 1=item sistema completo (nao desinstala)


; textos
pac_txt_titulo_info:    db 'MailOS Gerenciador PAC', 0
pac_txt_ram:            db 'Disponivel apenas na instalacao em disco.', 0
pac_txt_ram2:           db 'Nao e possivel instalar/atualizar na sessao RAM.', 0
pac_txt_origem:         db 'Origem: github.com/mai22sus/Mailos/releases', 0
pac_txt_versao:         db 'Versao do MailOS: 0.16.2027 (Beta v0.4)', 0
pac_txt_tabs_disp:      db 'Disponiveis', 0
pac_txt_tabs_inst:      db 'Instalados', 0
pac_txt_tabs_down:      db 'Downloads', 0
pac_txt_tabs_pend:      db 'Pendentes', 0
pac_txt_tabs_hist:      db 'Historico', 0
pac_txt_btn_atualizar:  db 'Atualizar', 0
pac_txt_btn_baixar:     db 'Baixar', 0
pac_txt_btn_instalar:   db 'Instalar', 0
pac_txt_btn_fechar:     db 'Fechar', 0
pac_txt_btn_desinstalar: db 'Desinstalar', 0
pac_txt_btn_excluir:    db 'Excluir', 0
pac_txt_status_desinst: db 'Desinstalacao marcada (reverte atualizacao).', 0
pac_txt_status_excluido:db 'Download excluido. Pacote mantem status local.', 0
pac_txt_nao_instalado:  db 'nao instalado', 0
pac_txt_ja_instalado:   db 'ja instalado', 0
pac_txt_pkg_nome:       db 'mailos-sistema-completo', 0
pac_txt_pkg_ver:        db '0.16.2027  (Beta v0.4)', 0
pac_txt_pkg_desc:       db 'Pacote completo do MailOS Beta', 0
pac_txt_sistema_completo: db 'MailOS (sistema completo)', 0
pac_txt_nao_remove:     db 'sistema (nao pode ser desinstalado)', 0
pac_txt_estado_baixado: db 'baixado (no disco)', 0
pac_txt_estado_pendente:db 'pendente (reiniciar)', 0
pac_txt_estado_inst:    db 'instalado', 0
pac_txt_detalhes:       db 'Detalhes:', 0
pac_txt_dep:            db 'Dependencias: nenhuma', 0
pac_txt_comp:           db 'Compatibilidade: MailOS Beta v0.4 x86_64 BIOS/Legacy', 0
pac_txt_aviso:          db 'Instalacao sera aplicada apos reiniciar.', 0
pac_txt_status_pronto:  db 'Clique em Atualizar para consultar a internet.', 0
pac_txt_status_lista:   db 'Lista atualizada (origem oficial).', 0
pac_txt_status_baixando:db 'Download registrado no disco (staging).', 0
pac_txt_status_inst:    db 'Instalacao marcada como pendente. Reinicie.', 0
pac_txt_status_erro:    db 'Operacao indisponivel nesta sessao.', 0
pac_txt_status_neterr:  db 'Nao foi possivel consultar agora (sem rede).', 0
pac_txt_hist_vazio:     db 'Sem eventos registrados.', 0
pac_txt_down_vazio:     db 'Nenhum pacote baixado.', 0
pac_txt_pend_vazio:     db 'Nenhuma atualizacao pendente.', 0
pac_txt_inst_vazio:     db 'Nenhum pacote instalado.', 0
pac_txt_disp_vazio:     db 'Nenhum pacote listado. Clique em Atualizar.', 0
pac_txt_reiniciar:      db 'Reinicie o MailOS para ativar mudancas.', 0
pac_txt_sha:            db 'Integridade: SHA-256/manifesto (verif. no boot)', 0

; ------------------------------------------------------------
; app_pac_abrir
; ------------------------------------------------------------
app_pac_abrir:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push r8

    mov eax, JANELA_TIPO_PAC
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
    mov byte [app_pac_estado], PAC_GUI_ESTADO_OK
    cmp byte [origem_boot_disco], 1
    je .estado_ok
    mov byte [app_pac_estado], PAC_GUI_ESTADO_RAM
.estado_ok:
    mov byte [app_pac_tab], PAC_TAB_DISPONIVEIS
    mov byte [app_pac_selecao], 0
    mov byte [app_pac_status], 0
    mov byte [app_pac_lista_carregada], 0

    mov eax, JANELA_TIPO_PAC
    mov ebx, 60
    mov ecx, 40
    mov edx, 560
    mov r8d, 340
    call janela_criar
    cmp eax, 0xFFFFFFFF
    je .fim
    mov [app_pac_idx_cache], eax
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

; ------------------------------------------------------------
; app_pac_desenhar_conteudo
; Entrada: EAX = indice janela
; ------------------------------------------------------------
app_pac_desenhar_conteudo:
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
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov r11d, [rsi + J_OFF_ALTURA]

    ; limpar área interna
    mov edi, JANELA_COR_FUNDO
    mov eax, r9d
    add eax, JANELA_TITULO_ALTURA + 2
    mov ebx, r11d
    sub ebx, JANELA_TITULO_ALTURA + 6
    mov ecx, r10d
    sub ecx, 6
    mov edx, r8d
    add edx, 3
    call barra_tarefas_preencher_retangulo

    ; cabeçalho
    lea rsi, [rel pac_txt_titulo_info]
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, 28
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_versao]
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, 44
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_origem]
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, 60
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    cmp byte [app_pac_estado], PAC_GUI_ESTADO_RAM
    jne .modo_disco

    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_ram]
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, 100
    mov r9d, eax
    mov ebx, 0x00A00000
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_ram2]
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .rodape

.modo_disco:
    mov eax, r12d
    call app_pac_desenhar_abas

    ; lista box
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, 0x00FFFFFF
    mov eax, r9d
    add eax, 108
    mov ebx, 88
    mov ecx, r10d
    sub ecx, 24
    mov edx, r8d
    add edx, 12
    call barra_tarefas_preencher_retangulo

    ; borda lista
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, MENU_INICIAR_COR_ESCURO
    mov eax, r9d
    add eax, 108
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 24
    mov edx, r8d
    add edx, 12
    call barra_tarefas_preencher_retangulo
    mov edi, MENU_INICIAR_COR_ESCURO
    mov eax, r9d
    add eax, 108
    mov ebx, 88
    mov ecx, 1
    mov edx, r8d
    add edx, 12
    call barra_tarefas_preencher_retangulo
    mov edi, MENU_INICIAR_COR_CLARA
    mov eax, r9d
    add eax, 195
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 24
    mov edx, r8d
    add edx, 12
    call barra_tarefas_preencher_retangulo
    mov edi, MENU_INICIAR_COR_CLARA
    mov eax, r9d
    add eax, 108
    mov ebx, 88
    mov ecx, 1
    mov edx, r8d
    add edx, r10d
    sub edx, 13
    call barra_tarefas_preencher_retangulo

    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]

    cmp byte [app_pac_tab], PAC_TAB_DISPONIVEIS
    je .tab_disp
    cmp byte [app_pac_tab], PAC_TAB_INSTALADOS
    je .tab_inst
    cmp byte [app_pac_tab], PAC_TAB_DOWNLOADS
    je .tab_down
    cmp byte [app_pac_tab], PAC_TAB_PENDENTES
    je .tab_pend
    jmp .tab_hist

.tab_disp:
    cmp byte [app_pac_lista_carregada], 1
    jne .disp_vazio
    ; linha separadora
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, 0x00C0C0C0
    mov eax, r9d
    add eax, 136
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 28
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo
    cmp byte [app_pac_selecao], 1
    jne .disp_nosel
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, 0x00000080
    mov eax, r9d
    add eax, 112
    mov ebx, 22
    mov ecx, r10d
    sub ecx, 28
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
.disp_nosel:
    ; seletor quadradinho/bolinha
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov eax, r8d
    add eax, 20
    mov ebx, r9d
    add ebx, 116
    xor cl, cl
    cmp byte [app_pac_selecao], 1
    jne .disp_radio
    mov cl, 1
.disp_radio:
    call app_desligar_desenhar_radio
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_pkg_nome]
    mov edi, r8d
    add edi, 40
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    cmp byte [app_pac_selecao], 1
    jne .disp_nome_cor
    mov ebx, 0x00FFFFFF
.disp_nome_cor:
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_pkg_ver]
    mov edi, r8d
    add edi, 230
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_pkg_desc]
    mov edi, r8d
    add edi, 40
    mov eax, r9d
    add eax, 142
    mov r9d, eax
    mov ebx, 0x00404040
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes
.disp_vazio:
    lea rsi, [rel pac_txt_disp_vazio]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes

.tab_inst:
    mov al, [app_pac_instalado]
    cmp al, 0
    je .inst_vazio
    ; linha separadora superior
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, 0x00C0C0C0
    mov eax, r9d
    add eax, 132
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 28
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo
    ; seletor (quadradinho/bolinha)
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov eax, r8d
    add eax, 20
    mov ebx, r9d
    add ebx, 116
    xor cl, cl
    cmp byte [app_pac_selecao], 1
    jne .inst_radio
    mov cl, 1
.inst_radio:
    call app_desligar_desenhar_radio
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_sistema_completo]
    mov edi, r8d
    add edi, 40
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_nao_remove]
    cmp byte [app_pac_item_sistema], 1
    je .inst_lbl
    lea rsi, [rel pac_txt_estado_inst]
.inst_lbl:
    mov edi, r8d
    add edi, 260
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, 0x00808080
    cmp byte [app_pac_item_sistema], 1
    je .inst_lbl_cor
    mov ebx, 0x00006000
.inst_lbl_cor:
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes
.inst_vazio:
    lea rsi, [rel pac_txt_inst_vazio]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes

.tab_down:
    cmp byte [app_pac_baixado], 1
    je .down_show
    cmp byte [app_pac_lista_carregada], 1
    je .down_show_deleted
    jmp .down_vazio
.down_show:
    ; separador
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, 0x00C0C0C0
    mov eax, r9d
    add eax, 132
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 28
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo
    ; seletor
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov eax, r8d
    add eax, 20
    mov ebx, r9d
    add ebx, 116
    xor cl, cl
    cmp byte [app_pac_selecao], 1
    jne .down_radio
    mov cl, 1
.down_radio:
    call app_desligar_desenhar_radio
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_pkg_nome]
    mov edi, r8d
    add edi, 40
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_estado_baixado]
    mov edi, r8d
    add edi, 260
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes
.down_show_deleted:
    ; separador
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, 0x00C0C0C0
    mov eax, r9d
    add eax, 132
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 28
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_pkg_nome]
    mov edi, r8d
    add edi, 40
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_ja_instalado]
    cmp byte [app_pac_instalado], 1
    je .down_stat_ok
    lea rsi, [rel pac_txt_nao_instalado]
.down_stat_ok:
    mov edi, r8d
    add edi, 260
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes
.down_vazio:
    lea rsi, [rel pac_txt_down_vazio]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes

.tab_pend:
    cmp byte [app_pac_pendente], 1
    jne .pend_vazio
    ; separador
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, 0x00C0C0C0
    mov eax, r9d
    add eax, 132
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 28
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo
    cmp byte [app_pac_selecao], 1
    jne .pend_nosel
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, 0x00000080
    mov eax, r9d
    add eax, 112
    mov ebx, 22
    mov ecx, r10d
    sub ecx, 28
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
.pend_nosel:
    ; seletor
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov eax, r8d
    add eax, 20
    mov ebx, r9d
    add ebx, 116
    xor cl, cl
    cmp byte [app_pac_selecao], 1
    jne .pend_radio
    mov cl, 1
.pend_radio:
    call app_desligar_desenhar_radio
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_pkg_nome]
    mov edi, r8d
    add edi, 40
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    cmp byte [app_pac_selecao], 1
    jne .pend_nome_cor
    mov ebx, 0x00FFFFFF
.pend_nome_cor:
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_estado_pendente]
    mov edi, r8d
    add edi, 260
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, 0x00804000
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes
.pend_vazio:
    lea rsi, [rel pac_txt_pend_vazio]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes

.tab_hist:
    ; mostra histórico (apenas pacotes, sem seleção e sem sistema completo)
    cmp byte [app_pac_lista_carregada], 1
    je .hist_show
    cmp byte [app_pac_baixado], 1
    je .hist_show
    cmp byte [app_pac_pendente], 1
    je .hist_show
    lea rsi, [rel pac_txt_hist_vazio]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .detalhes
.hist_show:
    ; separador
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r10d, [rsi + J_OFF_LARGURA]
    mov edi, 0x00C0C0C0
    mov eax, r9d
    add eax, 132
    mov ebx, 1
    mov ecx, r10d
    sub ecx, 28
    mov edx, r8d
    add edx, 14
    call barra_tarefas_preencher_retangulo
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_pkg_nome]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    ; status do histórico
    lea rsi, [rel pac_txt_estado_inst]
    cmp byte [app_pac_pendente], 1
    jne .hist_stat2
    lea rsi, [rel pac_txt_estado_pendente]
    jmp .hist_stat_draw
.hist_stat2:
    cmp byte [app_pac_baixado], 1
    jne .hist_stat_draw
    lea rsi, [rel pac_txt_estado_baixado]
.hist_stat_draw:
    mov edi, r8d
    add edi, 260
    mov eax, r9d
    add eax, 118
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

.detalhes:
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]

    lea rsi, [rel pac_txt_detalhes]
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, 206
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_dep]
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, 222
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_comp]
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, 238
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_aviso]
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, 254
    mov r9d, eax
    mov ebx, 0x00000080
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    mov eax, r12d
    call app_pac_desenhar_botoes

.rodape:
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]

    lea rsi, [rel pac_txt_status_pronto]
    cmp byte [app_pac_status], 1
    jne .st2
    lea rsi, [rel pac_txt_status_lista]
.st2:
    cmp byte [app_pac_status], 2
    jne .st3
    lea rsi, [rel pac_txt_status_baixando]
.st3:
    cmp byte [app_pac_status], 3
    jne .st4
    lea rsi, [rel pac_txt_reiniciar]
.st4:
    cmp byte [app_pac_status], 4
    jne .st5
    lea rsi, [rel pac_txt_status_erro]
.st5:
    cmp byte [app_pac_status], 5
    jne .st6
    lea rsi, [rel pac_txt_status_neterr]
.st6:
    cmp byte [app_pac_status], 6
    jne .st7
    lea rsi, [rel pac_txt_status_desinst]
.st7:
    cmp byte [app_pac_status], 7
    jne .st_draw
    lea rsi, [rel pac_txt_status_excluido]
.st_draw:
    mov edi, r8d
    add edi, 12
    mov eax, r9d
    add eax, r11d
    sub eax, 18
    mov r9d, eax
    mov ebx, 0x00404040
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
; app_pac_desenhar_abas
; Entrada: EAX = idx janela
; ------------------------------------------------------------
app_pac_desenhar_abas:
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

    ; Disponiveis
    mov eax, r8d
    add eax, 12
    mov ebx, r9d
    add ebx, 82
    mov ecx, 84
    mov edx, 20
    mov r10b, 0
    cmp byte [app_pac_tab], PAC_TAB_DISPONIVEIS
    jne .a1
    mov r10b, 1
.a1:
    mov r8b, r10b
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_tabs_disp]
    mov edi, r8d
    add edi, 18
    mov eax, r9d
    add eax, 86
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; Instalados
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov eax, r8d
    add eax, 100
    mov ebx, r9d
    add ebx, 82
    mov ecx, 76
    mov edx, 20
    mov r10b, 0
    cmp byte [app_pac_tab], PAC_TAB_INSTALADOS
    jne .a2
    mov r10b, 1
.a2:
    mov r8b, r10b
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_tabs_inst]
    mov edi, r8d
    add edi, 108
    mov eax, r9d
    add eax, 86
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; Downloads
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov eax, r8d
    add eax, 180
    mov ebx, r9d
    add ebx, 82
    mov ecx, 76
    mov edx, 20
    mov r10b, 0
    cmp byte [app_pac_tab], PAC_TAB_DOWNLOADS
    jne .a3
    mov r10b, 1
.a3:
    mov r8b, r10b
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_tabs_down]
    mov edi, r8d
    add edi, 188
    mov eax, r9d
    add eax, 86
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; Pendentes
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov eax, r8d
    add eax, 260
    mov ebx, r9d
    add ebx, 82
    mov ecx, 76
    mov edx, 20
    mov r10b, 0
    cmp byte [app_pac_tab], PAC_TAB_PENDENTES
    jne .a4
    mov r10b, 1
.a4:
    mov r8b, r10b
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_tabs_pend]
    mov edi, r8d
    add edi, 268
    mov eax, r9d
    add eax, 86
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; Historico
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov eax, r8d
    add eax, 340
    mov ebx, r9d
    add ebx, 82
    mov ecx, 72
    mov edx, 20
    mov r10b, 0
    cmp byte [app_pac_tab], PAC_TAB_HISTORICO
    jne .a5
    mov r10b, 1
.a5:
    mov r8b, r10b
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    lea rsi, [rel pac_txt_tabs_hist]
    mov edi, r8d
    add edi, 350
    mov eax, r9d
    add eax, 86
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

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
; app_pac_desenhar_botoes
; Entrada: EAX = idx janela
; ------------------------------------------------------------
app_pac_desenhar_botoes:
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
    mov r11d, [rsi + J_OFF_ALTURA]

    ; Atualizar (sempre visível)
    mov eax, r8d
    add eax, 12
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 44
    mov ecx, 80
    mov edx, 22
    xor r8b, r8b
    cmp byte [app_pac_btn_press], 1
    jne .btn_atualizar_np
    mov r8b, 1
.btn_atualizar_np:
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    lea rsi, [rel pac_txt_btn_atualizar]
    mov edi, r8d
    add edi, 20
    mov eax, r9d
    add eax, r11d
    sub eax, 38
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

    ; Botão secundário por aba
    cmp byte [app_pac_tab], PAC_TAB_DISPONIVEIS
    jne .sec_instalados
    ; Baixar
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov eax, r8d
    add eax, 100
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 44
    mov ecx, 70
    mov edx, 22
    xor r8b, r8b
    cmp byte [app_pac_btn_press], 2
    jne .btn_baixar_np
    mov r8b, 1
.btn_baixar_np:
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    lea rsi, [rel pac_txt_btn_baixar]
    mov edi, r8d
    add edi, 116
    mov eax, r9d
    add eax, r11d
    sub eax, 38
    mov r9d, eax
    mov ebx, 0x00808080
    cmp byte [app_pac_selecao], 1
    jne .baixar_cor
    cmp byte [app_pac_lista_carregada], 1
    jne .baixar_cor
    mov ebx, JANELA_COR_TEXTO
.baixar_cor:
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .btn_fechar

.sec_instalados:
    cmp byte [app_pac_tab], PAC_TAB_INSTALADOS
    jne .sec_downloads
    ; Desinstalar
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov eax, r8d
    add eax, 100
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 44
    mov ecx, 90
    mov edx, 22
    xor r8b, r8b
    cmp byte [app_pac_btn_press], 5
    jne .btn_des_np
    mov r8b, 1
.btn_des_np:
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    lea rsi, [rel pac_txt_btn_desinstalar]
    mov edi, r8d
    add edi, 106
    mov eax, r9d
    add eax, r11d
    sub eax, 38
    mov r9d, eax
    mov ebx, 0x00808080
    ; sistema completo nao pode ser desinstalado; pacotes normais podem
    cmp byte [app_pac_item_sistema], 1
    je .des_cor
    cmp byte [app_pac_selecao], 1
    jne .des_cor
    cmp byte [app_pac_instalado], 1
    jne .des_cor
    mov ebx, JANELA_COR_TEXTO
.des_cor:
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .btn_fechar

.sec_downloads:
    cmp byte [app_pac_tab], PAC_TAB_DOWNLOADS
    jne .sec_pendentes
    ; Excluir
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov eax, r8d
    add eax, 100
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 44
    mov ecx, 70
    mov edx, 22
    xor r8b, r8b
    cmp byte [app_pac_btn_press], 6
    jne .btn_exc_np
    mov r8b, 1
.btn_exc_np:
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    lea rsi, [rel pac_txt_btn_excluir]
    mov edi, r8d
    add edi, 114
    mov eax, r9d
    add eax, r11d
    sub eax, 38
    mov r9d, eax
    mov ebx, 0x00808080
    cmp byte [app_pac_selecao], 1
    jne .exc_cor
    cmp byte [app_pac_baixado], 1
    jne .exc_cor
    mov ebx, JANELA_COR_TEXTO
.exc_cor:
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto
    jmp .btn_fechar

.sec_pendentes:
    cmp byte [app_pac_tab], PAC_TAB_PENDENTES
    jne .btn_fechar
    ; Instalar
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov eax, r8d
    add eax, 100
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 44
    mov ecx, 70
    mov edx, 22
    xor r8b, r8b
    cmp byte [app_pac_btn_press], 3
    jne .btn_instalar_np
    mov r8b, 1
.btn_instalar_np:
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    lea rsi, [rel pac_txt_btn_instalar]
    mov edi, r8d
    add edi, 110
    mov eax, r9d
    add eax, r11d
    sub eax, 38
    mov r9d, eax
    mov ebx, 0x00808080
    cmp byte [app_pac_selecao], 1
    jne .inst_cor
    cmp byte [app_pac_pendente], 1
    jne .inst_cor
    mov ebx, JANELA_COR_TEXTO
.inst_cor:
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

.btn_fechar:
    ; Fechar
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    mov eax, r8d
    add eax, 470
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 44
    mov ecx, 70
    mov edx, 22
    xor r8b, r8b
    cmp byte [app_pac_btn_press], 4
    jne .btn_fechar_np
    mov r8b, 1
.btn_fechar_np:
    call janela_desenhar_botao_pequeno
    mov eax, r12d
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]
    lea rsi, [rel pac_txt_btn_fechar]
    mov edi, r8d
    add edi, 486
    mov eax, r9d
    add eax, r11d
    sub eax, 38
    mov r9d, eax
    mov ebx, JANELA_COR_TEXTO
    mov ecx, TEXTO_FUNDO_TRANSPARENTE
    call janela_desenhar_texto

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
; app_pac_hit_botao
; Entrada: EAX=mx, EBX=my, ECX=idx_janela, EDX=btn_id
; Saída: AL=1 se hit
; ------------------------------------------------------------
app_pac_hit_botao:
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

    mov r12d, eax   ; mx
    mov r13d, ebx   ; my
    mov r10d, edx   ; btn
    mov eax, ecx
    call janela_ptr
    mov r8d, [rsi + J_OFF_X]
    mov r9d, [rsi + J_OFF_Y]
    mov r11d, [rsi + J_OFF_ALTURA]

    xor al, al

    cmp r10d, 10
    je .tab0
    cmp r10d, 11
    je .tab1
    cmp r10d, 12
    je .tab2
    cmp r10d, 13
    je .tab3
    cmp r10d, 14
    je .tab4
    cmp r10d, 20
    je .row0

    ; botoes inferiores
    mov ebx, r9d
    add ebx, r11d
    sub ebx, 44
    mov ecx, 22

    cmp r10d, 0
    je .b_atualizar
    cmp r10d, 1
    je .b_baixar
    cmp r10d, 2
    je .b_instalar
    cmp r10d, 3
    je .b_fechar
    cmp r10d, 5
    je .b_desinstalar
    cmp r10d, 6
    je .b_excluir
    jmp .nao

.b_atualizar:
    mov eax, r8d
    add eax, 12
    mov esi, 80
    jmp .testa
.b_baixar:
    mov eax, r8d
    add eax, 100
    mov esi, 70
    jmp .testa
.b_instalar:
    mov eax, r8d
    add eax, 100
    mov esi, 70
    jmp .testa
.b_desinstalar:
    mov eax, r8d
    add eax, 100
    mov esi, 90
    jmp .testa
.b_excluir:
    mov eax, r8d
    add eax, 100
    mov esi, 70
    jmp .testa
.b_fechar:
    mov eax, r8d
    add eax, 470
    mov esi, 70
    jmp .testa

.tab0:
    mov eax, r8d
    add eax, 12
    mov ebx, r9d
    add ebx, 82
    mov esi, 84
    mov ecx, 20
    jmp .testa
.tab1:
    mov eax, r8d
    add eax, 100
    mov ebx, r9d
    add ebx, 82
    mov esi, 76
    mov ecx, 20
    jmp .testa
.tab2:
    mov eax, r8d
    add eax, 180
    mov ebx, r9d
    add ebx, 82
    mov esi, 76
    mov ecx, 20
    jmp .testa
.tab3:
    mov eax, r8d
    add eax, 260
    mov ebx, r9d
    add ebx, 82
    mov esi, 76
    mov ecx, 20
    jmp .testa
.tab4:
    mov eax, r8d
    add eax, 340
    mov ebx, r9d
    add ebx, 82
    mov esi, 72
    mov ecx, 20
    jmp .testa

.row0:
    ; linha do pacote na lista (área clicável)
    mov eax, r8d
    add eax, 12
    mov ebx, r9d
    add ebx, 108
    mov esi, [rsi + J_OFF_LARGURA]
    sub esi, 24
    mov ecx, 24
    jmp .testa

.testa:
    cmp r12d, eax
    jb .nao
    mov edi, eax
    add edi, esi
    cmp r12d, edi
    jae .nao
    cmp r13d, ebx
    jb .nao
    mov edi, ebx
    add edi, ecx
    cmp r13d, edi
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

; ------------------------------------------------------------
; app_pac_processar_mouse
; Saída: AL=1 consumiu ação, AH=2 fechar
; ------------------------------------------------------------
app_pac_processar_mouse:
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

    xor al, al
    xor ah, ah

    mov eax, JANELA_TIPO_PAC
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .fim
    mov r12d, eax
    cmp dword [janela_foco], eax
    jne .fim

    mov al, [mouse_botoes]
    and al, 1
    mov cl, [app_pac_mouse_antes]
    mov [app_pac_mouse_antes], al
    mov r13b, al        ; atual
    mov r10b, cl        ; anterior

    ; se há botão pressionado (animação), tratar release
    cmp byte [app_pac_btn_press], 0
    je .sem_press

    cmp r13b, 1
    je .press_hold

    ; soltou mouse: confirma se ainda está sobre o botão
    mov bl, [app_pac_btn_press]
    mov byte [app_pac_btn_press], 0
    cmp bl, 1
    je .rel_atualizar
    cmp bl, 2
    je .rel_baixar
    cmp bl, 3
    je .rel_instalar
    cmp bl, 4
    je .rel_fechar
    cmp bl, 5
    je .rel_desinstalar
    cmp bl, 6
    je .rel_excluir
    jmp .redesenha_consumiu

.rel_atualizar:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    xor edx, edx
    call app_pac_hit_botao
    cmp al, 1
    jne .redesenha_consumiu
    cmp byte [app_pac_tab], PAC_TAB_DISPONIVEIS
    jne .atualiza_secao_local
    call app_pac_tentar_atualizar_lista
    jmp .redesenha_consumiu
.atualiza_secao_local:
    mov byte [app_pac_status], 1
    jmp .redesenha_consumiu

.rel_baixar:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 1
    call app_pac_hit_botao
    cmp al, 1
    jne .redesenha_consumiu
    cmp byte [app_pac_tab], PAC_TAB_DISPONIVEIS
    jne .redesenha_consumiu
    cmp byte [app_pac_lista_carregada], 1
    jne .redesenha_consumiu
    cmp byte [app_pac_selecao], 1
    jne .redesenha_consumiu
    cmp byte [origem_boot_disco], 1
    jne .acao_erro
    mov byte [app_pac_baixado], 1
    mov byte [app_pac_pendente], 1
    mov byte [app_pac_status], 2
    mov byte [app_pac_selecao], 0
    jmp .redesenha_consumiu

.rel_instalar:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 2
    call app_pac_hit_botao
    cmp al, 1
    jne .redesenha_consumiu
    cmp byte [app_pac_tab], PAC_TAB_PENDENTES
    jne .redesenha_consumiu
    cmp byte [app_pac_selecao], 1
    jne .redesenha_consumiu
    cmp byte [origem_boot_disco], 1
    jne .acao_erro
    cmp byte [app_pac_pendente], 1
    jne .acao_erro
    mov byte [app_pac_status], 3
    mov byte [app_pac_selecao], 0
    jmp .redesenha_consumiu

.rel_desinstalar:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 5
    call app_pac_hit_botao
    cmp al, 1
    jne .redesenha_consumiu
    cmp byte [app_pac_tab], PAC_TAB_INSTALADOS
    jne .redesenha_consumiu
    cmp byte [app_pac_item_sistema], 1
    je .desinstalar_bloqueado
    cmp byte [app_pac_selecao], 1
    jne .redesenha_consumiu
    cmp byte [app_pac_instalado], 1
    jne .redesenha_consumiu
    ; desfaz atualização realizada (pacote)
    mov byte [app_pac_instalado], 0
    mov byte [app_pac_pendente], 0
    mov byte [app_pac_baixado], 0
    mov byte [app_pac_selecao], 0
    mov byte [app_pac_status], 6
    jmp .redesenha_consumiu
.desinstalar_bloqueado:
    mov byte [app_pac_status], 4
    jmp .redesenha_consumiu

.rel_excluir:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 6
    call app_pac_hit_botao
    cmp al, 1
    jne .redesenha_consumiu
    cmp byte [app_pac_tab], PAC_TAB_DOWNLOADS
    jne .redesenha_consumiu
    cmp byte [app_pac_selecao], 1
    jne .redesenha_consumiu
    cmp byte [app_pac_baixado], 1
    jne .redesenha_consumiu
    ; exclui apenas o pacote baixado
    mov byte [app_pac_baixado], 0
    mov byte [app_pac_selecao], 0
    mov byte [app_pac_status], 7
    jmp .redesenha_consumiu

.acao_erro:
    mov byte [app_pac_status], 4
    jmp .redesenha_consumiu

.rel_fechar:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 3
    call app_pac_hit_botao
    cmp al, 1
    jne .redesenha_consumiu
    mov al, 0
    mov ah, 2
    jmp .fim

.press_hold:
    mov al, 1
    xor ah, ah
    jmp .fim

.redesenha_consumiu:
    mov al, 1
    xor ah, ah
    jmp .fim

.sem_press:
    ; só reage no clique (borda de subida)
    cmp r13b, 1
    jne .fim
    cmp r10b, 0
    jne .fim

    ; --- botao fechar (titlebar) ---
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call terminal_janela_hit_close
    cmp al, 1
    jne .chk_min
    mov al, 0
    mov ah, 2
    jmp .fim

.chk_min:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call terminal_janela_hit_minimizar
    cmp al, 1
    jne .chk_max
    mov eax, r12d
    call janela_minimizar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov al, 1
    xor ah, ah
    jmp .fim

.chk_max:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call terminal_janela_hit_maximizar
    cmp al, 1
    jne .chk_titulo
    mov eax, r12d
    call janela_toggle_maximizar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov al, 1
    xor ah, ah
    jmp .fim

.chk_titulo:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    call janela_hit_titulo_generico
    cmp al, 1
    jne .chk_tabs
    mov eax, r12d
    call janela_titulo_duplo_clique
    cmp al, 1
    jne .inicia_drag
    mov eax, r12d
    call janela_toggle_maximizar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    mov al, 1
    xor ah, ah
    jmp .fim
.inicia_drag:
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
    mov al, 1
    xor ah, ah
    jmp .fim

.chk_tabs:
    ; seleção de item na lista
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 20
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_tabs_real
    cmp byte [app_pac_tab], PAC_TAB_DISPONIVEIS
    jne .sel_inst
    cmp byte [app_pac_lista_carregada], 1
    jne .redesenha_consumiu
    mov byte [app_pac_selecao], 1
    jmp .redesenha_consumiu
.sel_inst:
    cmp byte [app_pac_tab], PAC_TAB_INSTALADOS
    jne .sel_down
    cmp byte [app_pac_instalado], 1
    jne .redesenha_consumiu
    mov byte [app_pac_selecao], 1
    jmp .redesenha_consumiu
.sel_down:
    cmp byte [app_pac_tab], PAC_TAB_DOWNLOADS
    jne .sel_pend
    cmp byte [app_pac_baixado], 1
    jne .redesenha_consumiu
    mov byte [app_pac_selecao], 1
    jmp .redesenha_consumiu
.sel_pend:
    cmp byte [app_pac_tab], PAC_TAB_PENDENTES
    jne .chk_tabs_real
    cmp byte [app_pac_pendente], 1
    jne .redesenha_consumiu
    mov byte [app_pac_selecao], 1
    jmp .redesenha_consumiu

.chk_tabs_real:
    ; abas (clique imediato)
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 10
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_tab1
    mov byte [app_pac_tab], PAC_TAB_DISPONIVEIS
    mov byte [app_pac_selecao], 0
    jmp .redesenha_consumiu
.chk_tab1:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 11
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_tab2
    mov byte [app_pac_tab], PAC_TAB_INSTALADOS
    mov byte [app_pac_selecao], 0
    jmp .redesenha_consumiu
.chk_tab2:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 12
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_tab3
    mov byte [app_pac_tab], PAC_TAB_DOWNLOADS
    mov byte [app_pac_selecao], 0
    jmp .redesenha_consumiu
.chk_tab3:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 13
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_tab4
    mov byte [app_pac_tab], PAC_TAB_PENDENTES
    mov byte [app_pac_selecao], 0
    jmp .redesenha_consumiu
.chk_tab4:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 14
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_atualizar
    mov byte [app_pac_tab], PAC_TAB_HISTORICO
    mov byte [app_pac_selecao], 0
    jmp .redesenha_consumiu

    ; botoes com animacao press/release
.chk_atualizar:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    xor edx, edx
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_secundario
    mov byte [app_pac_btn_press], 1
    jmp .redesenha_consumiu

.chk_secundario:
    cmp byte [app_pac_tab], PAC_TAB_DISPONIVEIS
    jne .sec_press_inst
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 1
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_fechar
    mov byte [app_pac_btn_press], 2
    jmp .redesenha_consumiu
.sec_press_inst:
    cmp byte [app_pac_tab], PAC_TAB_INSTALADOS
    jne .sec_press_down
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 5
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_fechar
    mov byte [app_pac_btn_press], 5
    jmp .redesenha_consumiu
.sec_press_down:
    cmp byte [app_pac_tab], PAC_TAB_DOWNLOADS
    jne .sec_press_pend
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 6
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_fechar
    mov byte [app_pac_btn_press], 6
    jmp .redesenha_consumiu
.sec_press_pend:
    cmp byte [app_pac_tab], PAC_TAB_PENDENTES
    jne .chk_fechar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 2
    call app_pac_hit_botao
    cmp al, 1
    jne .chk_fechar
    mov byte [app_pac_btn_press], 3
    jmp .redesenha_consumiu

.chk_fechar:
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    mov ecx, r12d
    mov edx, 3
    call app_pac_hit_botao
    cmp al, 1
    jne .nada
    mov byte [app_pac_btn_press], 4
    jmp .redesenha_consumiu

.nada:
    xor al, al
    xor ah, ah
    jmp .fim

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
    ret

; ------------------------------------------------------------
; app_pac_tentar_atualizar_lista
; Só marca lista como carregada se houver rede (consulta internet).
; ------------------------------------------------------------
app_pac_tentar_atualizar_lista:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    ; consulta status de rede via syscall (SYS_REDE_INFO)
    ; struct retorno (mínimo): +0 = presente/link/up flags (dependendo da implementação)
    ; Usamos uma heurística simples: se syscall retorna rax != 0 e campo[0] != 0, considera rede ativa.
    mov rax, SYS_REDE_INFO
    lea rbx, [rel app_pac_tmp_buf]
    xor rcx, rcx
    int 0x80
    cmp rax, 0
    je .sem_rede
    mov al, [rel app_pac_tmp_buf]
    cmp al, 0
    je .sem_rede

    mov byte [app_pac_lista_carregada], 1
    mov byte [app_pac_status], 1
    jmp .fim

.sem_rede:
    mov byte [app_pac_lista_carregada], 0
    mov byte [app_pac_status], 5
.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; app_pac_fechar
; ------------------------------------------------------------
app_pac_fechar:
    push rax
    push rbx
    mov eax, JANELA_TIPO_PAC
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .fim
    mov ebx, eax
    mov eax, ebx
    call janela_fechar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
.fim:
    pop rbx
    pop rax
    ret

app_pac_mouse_antes: db 0
app_pac_pad2: db 0,0,0
