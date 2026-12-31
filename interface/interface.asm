; ============================================================
; MailOS Beta v0.1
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

    ; Inicializar e desenhar relógio (canto inferior direito)
    call relogio_inicializar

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
    je .atualizar_relogio
    mov eax, [mouse_x]
    mov ebx, [mouse_y]
    call cursor_atualizar_posicao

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
%include "interface/jpg_decodificar.asm"
%include "interface/jpg_leitor.asm"
%include "interface/jpg_huffman.asm"
%include "interface/jpg_idct.asm"
%include "interface/jpg_cor.asm"
