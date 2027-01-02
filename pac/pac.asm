; ============================================================
; MailOS Beta v0.4 - PAC (programa independente)
; Arquivo: pac/pac.asm
; Executável independente em /programas/PAC.
; O gerenciador gráfico PAC é integrado à interface gráfica
; e disponível apenas em instalação persistente em disco.
; ============================================================
BITS 64
ORG 0x00400000

SYS_ESCREVER_CARACTERE equ 1
SYS_ESCREVER_TEXTO     equ 2
SYS_LER_TECLA          equ 3
SYS_LIMPAR_TELA        equ 5
SYS_SAIR_PROGRAMA      equ 8
SYS_DEFINIR_COR_VGA    equ 29
SYS_POSICIONAR_CURSOR  equ 30
SYS_OBTER_ORIGEM_BOOT  equ 36

TECLA_ESC   equ 27
TECLA_ENTER equ 10

COR_TELA    equ 0x1F
COR_TITULO  equ 0x1E
COR_TEXTO   equ 0x1F
COR_AVISO   equ 0x1C
COR_OK      equ 0x1A

inicio_pac:
    mov rax, SYS_LIMPAR_TELA
    int 0x80

    mov rax, SYS_DEFINIR_COR_VGA
    mov rbx, COR_TELA
    int 0x80

    mov rax, SYS_POSICIONAR_CURSOR
    mov rbx, 2
    mov rcx, 20
    int 0x80
    mov rax, SYS_DEFINIR_COR_VGA
    mov rbx, COR_TITULO
    int 0x80
    mov rax, SYS_ESCREVER_TEXTO
    mov rbx, msg_titulo
    mov rcx, msg_titulo_fim - msg_titulo
    int 0x80

    mov rax, SYS_POSICIONAR_CURSOR
    mov rbx, 4
    mov rcx, 6
    int 0x80
    mov rax, SYS_DEFINIR_COR_VGA
    mov rbx, COR_TEXTO
    int 0x80
    mov rax, SYS_ESCREVER_TEXTO
    mov rbx, msg_versao
    mov rcx, msg_versao_fim - msg_versao
    int 0x80

    mov rax, SYS_POSICIONAR_CURSOR
    mov rbx, 5
    mov rcx, 6
    int 0x80
    mov rax, SYS_ESCREVER_TEXTO
    mov rbx, msg_origem
    mov rcx, msg_origem_fim - msg_origem
    int 0x80

    mov rax, SYS_POSICIONAR_CURSOR
    mov rbx, 7
    mov rcx, 6
    int 0x80
    mov rax, SYS_DEFINIR_COR_VGA
    mov rbx, COR_AVISO
    int 0x80
    mov rax, SYS_ESCREVER_TEXTO
    mov rbx, msg_gui
    mov rcx, msg_gui_fim - msg_gui
    int 0x80

    mov rax, SYS_POSICIONAR_CURSOR
    mov rbx, 8
    mov rcx, 6
    int 0x80
    mov rax, SYS_ESCREVER_TEXTO
    mov rbx, msg_gui2
    mov rcx, msg_gui2_fim - msg_gui2
    int 0x80

    mov rax, SYS_OBTER_ORIGEM_BOOT
    int 0x80
    cmp rax, 1
    je .em_disco

    mov rax, SYS_POSICIONAR_CURSOR
    mov rbx, 10
    mov rcx, 6
    int 0x80
    mov rax, SYS_DEFINIR_COR_VGA
    mov rbx, COR_AVISO
    int 0x80
    mov rax, SYS_ESCREVER_TEXTO
    mov rbx, msg_ram
    mov rcx, msg_ram_fim - msg_ram
    int 0x80
    jmp .rodape

.em_disco:
    mov rax, SYS_POSICIONAR_CURSOR
    mov rbx, 10
    mov rcx, 6
    int 0x80
    mov rax, SYS_DEFINIR_COR_VGA
    mov rbx, COR_OK
    int 0x80
    mov rax, SYS_ESCREVER_TEXTO
    mov rbx, msg_disco
    mov rcx, msg_disco_fim - msg_disco
    int 0x80

.rodape:
    mov rax, SYS_POSICIONAR_CURSOR
    mov rbx, 14
    mov rcx, 6
    int 0x80
    mov rax, SYS_DEFINIR_COR_VGA
    mov rbx, COR_TEXTO
    int 0x80
    mov rax, SYS_ESCREVER_TEXTO
    mov rbx, msg_sair
    mov rcx, msg_sair_fim - msg_sair
    int 0x80

.espera:
    mov rax, SYS_LER_TECLA
    int 0x80
    cmp al, TECLA_ESC
    je .sair
    cmp al, TECLA_ENTER
    je .sair
    jmp .espera

.sair:
    mov rax, SYS_SAIR_PROGRAMA
    int 0x80

msg_titulo: db 'MailOS Gerenciador PAC'
msg_titulo_fim:
msg_versao: db 'Versao: MailOS Beta v0.4 (compilacao 0.16.2027)'
msg_versao_fim:
msg_origem: db 'Origem: https://github.com/mai22sus/Mailos/releases'
msg_origem_fim:
msg_gui:    db 'Este gerenciador e integrado exclusivamente a interface grafica.'
msg_gui_fim:
msg_gui2:   db 'Abra pelo Menu Iniciar > Programas > PAC (instalacao em disco).'
msg_gui2_fim:
msg_ram:    db 'Sessao temporaria (RAM): PAC nao disponivel para instalar/atualizar.'
msg_ram_fim:
msg_disco:  db 'Instalacao em disco detectada: use o PAC pela interface grafica.'
msg_disco_fim:
msg_sair:   db 'Pressione ESC ou ENTER para sair.'
msg_sair_fim:
