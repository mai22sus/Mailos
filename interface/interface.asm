; ============================================================
; MailOS Beta
; Interface gráfica independente (usuário, ring 3)
; Arquivo: interface/interface.asm
; Ambiente gráfico com mouse PS/2 (polling) e cursor estilo Win95.
; ESC retorna ao terminal.
; ============================================================

BITS 64
ORG 0x00400000

; Syscalls
SYS_ESCREVER_CARACTERE equ 1
SYS_ESCREVER_TEXTO     equ 2
SYS_LER_TECLA          equ 3
SYS_HA_TECLA           equ 4
SYS_LIMPAR_TELA        equ 5
SYS_SAIR               equ 6
SYS_EXECUTAR_INTERFACE equ 7
SYS_SAIR_PROGRAMA      equ 8
SYS_OBTER_FB_INFO      equ 9
SYS_ATIVAR_GRAFICO     equ 10
SYS_DESATIVAR_GRAFICO  equ 11

SYS_CARREGAR_ARQUIVO   equ 15
SYS_EXECUTAR_INSTALADOR equ 28
SYS_DISCO_INFO         equ 31
SYS_INSTALAR_SISTEMA_DISCO equ 33
SYS_DESLIGAR           equ 34
SYS_REINICIAR          equ 35
SYS_OBTER_ORIGEM_BOOT  equ 36
SYS_HARDWARE_RESUMO    equ 37
SYS_MEMORIA_INFO       equ 38
SYS_REDE_INFO          equ 39
SYS_PACOTES_ORIGEM_URL equ 42

inicio_interface:
    ; Obter informações do framebuffer
    call desenho_carregar_fb_info
    cmp rax, 0
    jne .erro

    ; Detectar origem do boot (para ocultar instalador no disco)
    mov rax, SYS_OBTER_ORIGEM_BOOT
    int 0x80
    mov [origem_boot_disco], al

    ; Ativar modo gráfico
    mov rax, SYS_ATIVAR_GRAFICO
    int 0x80

    ; Fundo preto inicial
    mov edi, 0x00000000
    call desenho_preencher_tela

    ; Carregar e exibir logo.jpg (imagens/logo.jpg) por 3 segundos
    call jpg_carregar_e_mostrar_logo
    ; Capturar miniatura do logo (centro da tela) para o botão Iniciar
    call iniciar_capturar_logo
    ; Mesmo em erro, segue para a interface
    call jpg_delay_3s

    ; Pintar a tela com a cor da interface
    mov edi, COR_FUNDO_INTERFACE
    call desenho_preencher_tela

    ; Pintar a tela com a cor da interface
    mov edi, COR_FUNDO_INTERFACE
    call desenho_preencher_tela

    ; Desenhar barra de tarefas (estilo Win95) na parte inferior
    call barra_tarefas_desenhar

    ; Desenhar botão Iniciar (canto inferior esquerdo)
    call iniciar_botao_desenhar

    ; Inicializar e desenhar relógio (canto inferior direito)
    call relogio_inicializar

    ; Inicializar sistema de janelas
    call janelas_inicializar

    ; Inicializar mouse PS/2
    call mouse_inicializar

    ; Posicionar cursor no centro da tela
    mov eax, [fb_info + 12]
    shr eax, 1
    mov [mouse_x], eax
    mov eax, [fb_info + 16]
    shr eax, 1
    mov [mouse_y], eax

    ; Mostrar cursor
    call cursor_mostrar

.loop_principal:
    ; Atualizar mouse (polling PS/2)
    call mouse_atualizar

    ; Se houve movimento/alteração, atualizar cursor
    cmp byte [mouse_alterado], 0
    je .processar_janela
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    call relogio_tooltip_atualizar

.processar_janela:
    ; continuar arrasto global de janela (outline) se ativo
    cmp byte [janela_arrastando], 1
    jne .sem_arrasto_global
    call janela_arrasto_processar_global
    cmp al, 1
    je .atualizar_relogio
.sem_arrasto_global:
    ; Se janela de desligamento aberta (modal), processar primeiro
    mov eax, JANELA_TIPO_DESLIGAR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    jne .processar_desligar

    ; Se janela de saída aberta, processar mouse da janela
    mov eax, JANELA_TIPO_SAIDA
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .processar_iniciar

    ; só processar se houve alteração do mouse (evita flicker)
    cmp byte [mouse_alterado], 0
    je .processar_iniciar

    call app_saida_processar_mouse
    ; AL=1 redraw/consumiu, AH=acao (0 nada,1 sair,2 fechar/cancelar)
    cmp ah, 1
    je .sair_interface
    cmp ah, 2
    je .fechar_saida
    cmp al, 1
    jne .processar_iniciar
    ; redraw leve (janela já está sobre fundo escurecido)
    call cursor_ocultar
    mov eax, JANELA_TIPO_SAIDA
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .atualizar_relogio
    call janela_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualizar_relogio

.processar_instalador:
    cmp byte [mouse_alterado], 0

.processar_desligar:
    cmp byte [mouse_alterado], 0
    je .processar_iniciar

    call app_desligar_processar_mouse
    ; AL=1 redraw/consumiu, AH=acao (0 nada,1 confirmar,2 cancelar)
    cmp ah, 1
    je .confirmar_desligar
    cmp ah, 2
    je .fechar_desligar
    cmp al, 1
    jne .processar_iniciar
    ; redraw leve (janela já está sobre fundo escurecido)
    call cursor_ocultar
    mov eax, JANELA_TIPO_DESLIGAR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .atualizar_relogio
    call janela_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualizar_relogio

.confirmar_desligar:
    call cursor_ocultar
    call mouse_finalizar
    mov rax, SYS_DESATIVAR_GRAFICO
    int 0x80
    cmp byte [app_desligar_opcao], 1
    je .fazer_reiniciar
    mov rax, SYS_DESLIGAR
    int 0x80
    jmp .sair_interface
.fazer_reiniciar:
    mov rax, SYS_REINICIAR
    int 0x80
    jmp .sair_interface

.fechar_terminal:
    call terminal_janela_fechar
    jmp .atualizar_relogio

.fechar_desligar:
    mov eax, JANELA_TIPO_DESLIGAR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .atualizar_relogio
    call janela_fechar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualizar_relogio

.fechar_saida:
    mov eax, JANELA_TIPO_SAIDA
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .atualizar_relogio
    call janela_fechar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualizar_relogio

.processar_iniciar:
    ; Janelas normais (terminal/instalador) - respeitar foco
    mov eax, [janela_foco]
    cmp eax, 0xFFFFFFFF
    je .processar_iniciar_botao
    call janela_ptr
    mov eax, [rsi + J_OFF_TIPO]
    cmp eax, JANELA_TIPO_TERMINAL
    je .proc_term_first
    cmp eax, JANELA_TIPO_INSTALADOR
    je .proc_inst_first
    cmp eax, JANELA_TIPO_PAC
    je .proc_pac_first
    jmp .proc_term_first

.proc_term_first:
    call terminal_janela_esta_aberta
    cmp al, 1
    jne .proc_inst_second
    cmp byte [mouse_alterado], 0
    je .proc_inst_second
    call terminal_janela_processar_mouse
    cmp ah, 2
    je .fechar_terminal
    cmp al, 1
    je .atualizar_relogio
.proc_inst_second:
    mov eax, JANELA_TIPO_INSTALADOR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .proc_pac_second
    cmp byte [mouse_alterado], 0
    je .proc_pac_second
    call app_instalador_processar_mouse
    cmp ah, 2
    je .fechar_instalador
    cmp al, 1
    je .atualizar_relogio
.proc_pac_second:
    mov eax, JANELA_TIPO_PAC
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .processar_iniciar_botao
    cmp byte [mouse_alterado], 0
    je .processar_iniciar_botao
    call app_pac_processar_mouse
    cmp ah, 2
    je .fechar_pac
    cmp al, 1
    je .redesenhar_pac
    jmp .processar_iniciar_botao

.proc_inst_first:
    mov eax, JANELA_TIPO_INSTALADOR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .proc_term_second
    cmp byte [mouse_alterado], 0
    je .proc_term_second
    call app_instalador_processar_mouse
    cmp ah, 2
    je .fechar_instalador
    cmp al, 1
    je .atualizar_relogio
.proc_term_second:
    call terminal_janela_esta_aberta
    cmp al, 1
    jne .proc_pac_third
    cmp byte [mouse_alterado], 0
    je .proc_pac_third
    call terminal_janela_processar_mouse
    cmp ah, 2
    je .fechar_terminal
    cmp al, 1
    je .atualizar_relogio
.proc_pac_third:
    mov eax, JANELA_TIPO_PAC
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .processar_iniciar_botao
    cmp byte [mouse_alterado], 0
    je .processar_iniciar_botao
    call app_pac_processar_mouse
    cmp ah, 2
    je .fechar_pac
    cmp al, 1
    je .redesenhar_pac
    jmp .processar_iniciar_botao

.proc_pac_first:
    mov eax, JANELA_TIPO_PAC
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .proc_term_first
    cmp byte [mouse_alterado], 0
    je .proc_term_first
    call app_pac_processar_mouse
    cmp ah, 2
    je .fechar_pac
    cmp al, 1
    je .redesenhar_pac
    ; se nao consumiu, deixa cair para outras janelas/botoes
    jmp .proc_term_first

.fechar_instalador:
    call app_instalador_fechar
    jmp .atualizar_relogio

.redesenhar_pac:
    call cursor_ocultar
    mov eax, JANELA_TIPO_PAC
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    je .atualizar_relogio
    call janela_desenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .atualizar_relogio

.fechar_pac:
    call app_pac_fechar
    jmp .atualizar_relogio

.processar_iniciar_botao:
    ; Processar clique nos botões de janelas na barra de tarefas
    call barra_tarefas_processar_mouse
    cmp al, 1
    jne .proc_iniciar_menu
    ; consumido: sincroniza estado do iniciar para evitar clique fantasma
    mov al, [mouse_botoes]
    and al, 1
    mov [iniciar_mouse_antes], al
    jmp .atualizar_relogio
.proc_iniciar_menu:
    ; Processar clique/interação do botão Iniciar e menu
    call iniciar_processar_mouse

.atualizar_relogio:
    ; Atualizar relógio (HH:MM) quando minuto mudar
    call relogio_atualizar
    ; Tooltip de data ao passar mouse sobre o relógio
    call relogio_tooltip_atualizar
    ; expirar duplo clique da barra de título
    call janela_dblclick_tick

.verificar_tecla:
    ; Verificar tecla sem bloquear
    mov rax, SYS_HA_TECLA
    int 0x80
    cmp al, 0
    je .loop_principal

    mov rax, SYS_LER_TECLA
    int 0x80
    cmp al, 27
    je .tecla_esc

    ; se terminal aberto e em foco, enviar tecla para ele
    mov bl, al
    call terminal_janela_esta_aberta
    cmp al, 1
    jne .loop_principal
    mov eax, [janela_foco]
    cmp eax, [terminal_janela_idx]
    jne .loop_principal
    mov al, bl
    call terminal_janela_processar_tecla
    jmp .loop_principal

.tecla_esc:

    ; ESC: se janela de desligamento aberta, cancelar
    mov eax, JANELA_TIPO_DESLIGAR
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    jne .esc_cancelar_desligar

    ; ESC: se janela de saída aberta, cancelar; senão abrir confirmação
    mov eax, JANELA_TIPO_SAIDA
    call janela_obter_por_tipo
    cmp eax, 0xFFFFFFFF
    jne .esc_cancelar_saida

    ; abrir janela de confirmação (modal, com escurecimento)
    call app_saida_abrir
    call cursor_ocultar
    call app_saida_redesenhar_modal
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .loop_principal

.esc_cancelar_desligar:
    call janela_fechar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .loop_principal

.esc_cancelar_saida:
    call janela_fechar
    call cursor_ocultar
    call desktop_redesenhar
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao
    jmp .loop_principal

.sair_interface:
    ; ESC: sair
    call cursor_ocultar
    call mouse_finalizar

    mov rax, SYS_DESATIVAR_GRAFICO
    int 0x80

    mov rax, SYS_SAIR_PROGRAMA
    int 0x80

.erro:
    mov rax, SYS_SAIR_PROGRAMA
    int 0x80

; origem_boot_disco já definido em terminal/core.asm (incluído via terminal_janela.asm)
app_pac_tmp_buf: times 64 db 0

%include "interface/cores.asm"
%include "interface/desenho.asm"
%include "interface/font.asm"
%include "interface/text.asm"
%include "interface/teclado.asm"
%include "interface/mouse.asm"
%include "interface/cursor.asm"
%include "interface/barra_tarefas.asm"
%include "interface/relogio.asm"
%include "interface/iniciar.asm"
%include "interface/fonte_vertical.asm"
%include "interface/menu_iniciar.asm"
%include "interface/janelas.asm"
%include "interface/app_saida.asm"
%include "interface/app_desligar.asm"
%include "interface/app_instalador.asm"
%include "interface/terminal_janela.asm"
%include "interface/app_pac.asm"
%include "interface/jpg_decodificar.asm"
%include "interface/jpg_leitor.asm"
%include "interface/jpg_huffman.asm"
%include "interface/jpg_idct.asm"
%include "interface/jpg_cor.asm"
