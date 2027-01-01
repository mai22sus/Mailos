; ============================================================
; MailOS Beta v0.2 compilação 0.10.2027
; Terminal independente (usuário, ring 3)
; Arquivo: terminal/terminal.asm
; Comunica-se com o núcleo exclusivamente por chamadas de sistema (int 0x80).
; ============================================================

BITS 64
ORG 0x00200000

; Chamadas de sistema (interface documentada)
SYS_ESCREVER_CARACTERE equ 1
SYS_ESCREVER_TEXTO     equ 2
SYS_LER_TECLA          equ 3
SYS_HA_TECLA           equ 4
SYS_LIMPAR_TELA        equ 5
SYS_SAIR               equ 6
SYS_EXECUTAR_INTERFACE equ 7
SYS_EXECUTAR_INSTALADOR equ 28
SYS_USA_LISTAR         equ 16
SYS_USA_LER            equ 17
SYS_USA_ESCREVER       equ 18
SYS_USA_CRIAR          equ 19
SYS_USA_MKDIR          equ 20
SYS_USA_REMOVER        equ 21
SYS_USA_COPIAR         equ 22
SYS_USA_INFO           equ 23
SYS_USA_ISO_LISTAR     equ 26
SYS_USA_ISO_LER        equ 27
SYS_DESLIGAR           equ 34
SYS_REINICIAR          equ 35
SYS_OBTER_ORIGEM_BOOT  equ 36

inicio_terminal:
    call terminal_inicializar
    jmp terminal_loop_principal

; ------------------------------------------------------------
; Backend de I/O (modo texto / syscalls)
; ------------------------------------------------------------
terminal_io_escrever_texto:
    ; RBX=ptr, RCX=tam
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    ret

terminal_io_escrever_caractere:
    ; BL=char
    movzx rbx, bl
    mov rax, SYS_ESCREVER_CARACTERE
    int 0x80
    ret

terminal_io_ler_tecla:
    mov rax, SYS_LER_TECLA
    int 0x80
    ret

terminal_io_executar_interface:
    mov rax, SYS_EXECUTAR_INTERFACE
    int 0x80
    ret

terminal_io_executar_instalador:
    mov rax, SYS_EXECUTAR_INSTALADOR
    int 0x80
    ret

terminal_io_desligar:
    mov rax, SYS_DESLIGAR
    int 0x80
    ret

terminal_io_reiniciar:
    mov rax, SYS_REINICIAR
    int 0x80
    ret

terminal_io_obter_origem_boot:
    mov rax, SYS_OBTER_ORIGEM_BOOT
    int 0x80
    ret

%include "terminal/core.asm"
