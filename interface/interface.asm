; ============================================================
; MailOS Beta v0.1
; Interface gráfica independente (usuário, ring 3)
; Arquivo: interface/interface.asm
; Abre o ambiente gráfico e volta ao terminal ao pressionar ESC.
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

inicio_interface:
    ; Obter informações do framebuffer
    call desenho_carregar_fb_info
    cmp rax, 0
    jne .erro

    ; Ativar modo gráfico
    mov rax, SYS_ATIVAR_GRAFICO
    int 0x80

    ; Pintar a tela com a cor da interface
    mov edi, COR_FUNDO_INTERFACE
    call desenho_preencher_tela

    ; Aguardar ESC
.aguardar_esc:
    call teclado_aguardar_tecla
    cmp al, 27
    jne .aguardar_esc

    ; Desativar modo gráfico
    mov rax, SYS_DESATIVAR_GRAFICO
    int 0x80

    ; Voltar ao terminal
    mov rax, SYS_SAIR_PROGRAMA
    int 0x80

.erro:
    ; Se não houver framebuffer, apenas voltar ao terminal
    mov rax, SYS_SAIR_PROGRAMA
    int 0x80

%include "interface/cores.asm"
%include "interface/desenho.asm"
%include "interface/teclado.asm"
