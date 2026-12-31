; ============================================================
; MailOS Beta v0.2 compilação 0.8.2026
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
SYS_DESLIGAR           equ 34
SYS_REINICIAR          equ 35

inicio_interface:
    ; Obter informações do framebuffer
    call desenho_carregar_fb_info
    cmp rax, 0
    jne .erro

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

.processar_janela:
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

    ; manter estado do iniciar sincronizado (evita clique falso ao fechar janela)
    mov al, [mouse_botoes]
    and al, 1
    mov [iniciar_mouse_antes], al

    ; só processar se houve alteração do mouse (evita flicker)
    cmp byte [mouse_alterado], 0
    je .atualizar_relogio

    call app_saida_processar_mouse
    ; AL=1 redraw/consumiu, AH=acao (0 nada,1 sair,2 fechar/cancelar)
    cmp ah, 1
    je .sair_interface
    cmp ah, 2
    je .fechar_saida
    cmp al, 1
    jne .atualizar_relogio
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

.processar_desligar:
    ; manter estado do iniciar sincronizado
    mov al, [mouse_botoes]
    and al, 1
    mov [iniciar_mouse_antes], al

    cmp byte [mouse_alterado], 0
    je .atualizar_relogio

    call app_desligar_processar_mouse
    ; AL=1 redraw/consumiu, AH=acao (0 nada,1 confirmar,2 cancelar)
    cmp ah, 1
    je .confirmar_desligar
    cmp ah, 2
    je .fechar_desligar
    cmp al, 1
    jne .atualizar_relogio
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
    ; Processar clique/interação do botão Iniciar e menu
    call iniciar_processar_mouse

.atualizar_relogio:
    ; Atualizar relógio (HH:MM) quando minuto mudar
    call relogio_atualizar

.verificar_tecla:
    ; Verificar tecla sem bloquear
    mov rax, SYS_HA_TECLA
    int 0x80
    cmp al, 0
    je .loop_principal

    mov rax, SYS_LER_TECLA
    int 0x80
    cmp al, 27
    jne .loop_principal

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
%include "interface/jpg_decodificar.asm"
%include "interface/jpg_leitor.asm"
%include "interface/jpg_huffman.asm"
%include "interface/jpg_idct.asm"
%include "interface/jpg_cor.asm"
