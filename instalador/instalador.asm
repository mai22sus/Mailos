; ============================================================
; MailOS Beta v0.2 - Instalador (modo texto, programa separado)
; Arquivo: instalador/instalador.asm
; ============================================================
BITS 64
ORG 0x00400000

; Syscalls
SYS_ESCREVER_CARACTERE equ 1
SYS_ESCREVER_TEXTO     equ 2
SYS_LER_TECLA          equ 3
SYS_LIMPAR_TELA        equ 5
SYS_SAIR_PROGRAMA      equ 8
SYS_USA_ESCREVER       equ 18
SYS_USA_INFO           equ 23
SYS_USA_MONTAR         equ 24
SYS_USA_FORMATAR       equ 25
SYS_USA_ISO_LER        equ 27
SYS_DEFINIR_COR_VGA    equ 29
SYS_POSICIONAR_CURSOR  equ 30
SYS_DISCO_INFO         equ 31
SYS_INSTALAR_BOOT_DISCO equ 32
SYS_INSTALAR_SISTEMA_DISCO equ 33

TECLA_CIMA   equ 128
TECLA_BAIXO  equ 129
TECLA_ESC    equ 27
TECLA_ENTER  equ 10

COR_TELA      equ 0x1F   ; branco sobre azul
COR_TITULO    equ 0x1E   ; amarelo sobre azul
COR_DESTAQUE  equ 0x70   ; preto sobre cinza claro (seleção)
COR_AVISO     equ 0x1E   ; amarelo
COR_TEXTO     equ 0x1F
COR_SUCESSO   equ 0x1A   ; verde claro sobre azul
COR_BARRA     equ 0x70   ; preto sobre cinza claro

inicio_instalador:
    mov byte [opcao_menu], 0

.tela_inicial:
    call desenhar_tela_base
    ; título
    mov bl, 2
    mov cl, 20
    call set_cursor
    mov bl, COR_TITULO
    call set_cor
    mov rbx, msg_titulo
    mov rcx, msg_titulo_fim - msg_titulo
    call print

    mov bl, 4
    mov cl, 6
    call set_cursor
    mov bl, COR_TEXTO
    call set_cor
    mov rbx, msg_intro
    mov rcx, msg_intro_fim - msg_intro
    call print

    mov bl, 5
    mov cl, 6
    call set_cursor
    mov rbx, msg_intro2
    mov rcx, msg_intro2_fim - msg_intro2
    call print

    mov bl, 7
    mov cl, 6
    call set_cursor
    mov rbx, msg_disco
    mov rcx, msg_disco_fim - msg_disco
    call print

    ; mostrar info disco
    call mostrar_info_disco

    mov bl, 16
    mov cl, 6
    call set_cursor
    mov bl, COR_TEXTO
    call set_cor
    mov rbx, msg_ajuda
    mov rcx, msg_ajuda_fim - msg_ajuda
    call print

    call desenhar_menu

.menu_loop:
    call ler_tecla
    cmp al, TECLA_CIMA
    je .cima
    cmp al, TECLA_BAIXO
    je .baixo
    cmp al, TECLA_ENTER
    je .enter
    cmp al, TECLA_ESC
    je .cancelar
    jmp .menu_loop
.cima:
    mov byte [opcao_menu], 0
    call desenhar_menu
    jmp .menu_loop
.baixo:
    mov byte [opcao_menu], 1
    call desenhar_menu
    jmp .menu_loop
.enter:
    cmp byte [opcao_menu], 0
    je .confirmar
    jmp .cancelar

.cancelar:
    mov rax, SYS_USA_MONTAR
    mov rbx, 1
    int 0x80
    call restaurar_cor
    mov rax, SYS_SAIR_PROGRAMA
    int 0x80
    jmp .cancelar

.confirmar:
    call tela_confirmacao
    cmp al, 1
    jne .tela_inicial
    call tela_instalacao
    jmp .fim

.fim:
    ; aguardar tecla e sair
    call ler_tecla
    ; restaurar montagem RAM do UltraSA (volatil) para o terminal
    mov rax, SYS_USA_MONTAR
    mov rbx, 1
    int 0x80
    call restaurar_cor
    mov rax, SYS_SAIR_PROGRAMA
    int 0x80
    jmp .fim

; ------------------------------------------------------------
; Helpers
; ------------------------------------------------------------
set_cor:
    ; BL = atributo
    movzx rbx, bl
    mov rax, SYS_DEFINIR_COR_VGA
    int 0x80
    ret

set_cursor:
    ; BL = linha, CL = coluna
    movzx rbx, bl
    movzx rcx, cl
    mov rax, SYS_POSICIONAR_CURSOR
    int 0x80
    ret

print:
    ; RBX = ptr, RCX = len
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    ret

print_z:
    ; RBX = ptr string terminada em 0
    push rsi
    push rcx
    mov rsi, rbx
    xor rcx, rcx
.c:
    cmp byte [rsi+rcx], 0
    je .ok
    inc rcx
    jmp .c
.ok:
    mov rax, SYS_ESCREVER_TEXTO
    int 0x80
    pop rcx
    pop rsi
    ret

ler_tecla:
    mov rax, SYS_LER_TECLA
    int 0x80
    ret

restaurar_cor:
    mov bl, 0x07
    call set_cor
    mov rax, SYS_LIMPAR_TELA
    int 0x80
    ret

limpar_tela:
    push r12
    mov rax, SYS_LIMPAR_TELA
    int 0x80
    mov bl, COR_TELA
    call set_cor
    xor r12d, r12d
.linha:
    mov bl, r12b
    xor cl, cl
    call set_cursor
    mov rbx, msg_linha_vazia
    mov rcx, 80
    call print
    inc r12d
    cmp r12d, 25
    jb .linha
    pop r12
    ret

desenhar_tela_base:
    call limpar_tela

    ; barra topo
    mov bl, 0
    mov cl, 0
    call set_cursor
    mov bl, COR_BARRA
    call set_cor
    mov rbx, msg_barra_topo
    mov rcx, msg_barra_topo_fim - msg_barra_topo
    call print

    ; barra rodapé
    mov bl, 24
    mov cl, 0
    call set_cursor
    mov bl, COR_BARRA
    call set_cor
    mov rbx, msg_barra_rodape
    mov rcx, msg_barra_rodape_fim - msg_barra_rodape
    call print

    ; caixa
    mov bl, 2
    mov cl, 3
    call set_cursor
    mov bl, COR_TEXTO
    call set_cor
    mov rbx, msg_box_top
    mov rcx, msg_box_top_fim - msg_box_top
    call print
    mov bl, 21
    mov cl, 3
    call set_cursor
    mov rbx, msg_box_bot
    mov rcx, msg_box_bot_fim - msg_box_bot
    call print

    mov bl, COR_TELA
    call set_cor
    call cursor_fora
    ret

desenhar_menu:
    ; opção 0
    mov bl, 12
    mov cl, 28
    call set_cursor
    cmp byte [opcao_menu], 0
    jne .op0n
    mov bl, COR_DESTAQUE
    call set_cor
    jmp .op0p
.op0n:
    mov bl, COR_TEXTO
    call set_cor
.op0p:
    mov rbx, msg_op_continuar
    mov rcx, msg_op_continuar_fim - msg_op_continuar
    call print

    ; opção 1
    mov bl, 14
    mov cl, 28
    call set_cursor
    cmp byte [opcao_menu], 1
    jne .op1n
    mov bl, COR_DESTAQUE
    call set_cor
    jmp .op1p
.op1n:
    mov bl, COR_TEXTO
    call set_cor
.op1p:
    mov rbx, msg_op_cancelar
    mov rcx, msg_op_cancelar_fim - msg_op_cancelar
    call print
    mov bl, COR_TEXTO
    call set_cor
    call cursor_fora
    ret

cursor_fora:
    mov bl, 24
    mov cl, 79
    call set_cursor
    ret

mostrar_info_disco:
    mov rax, SYS_DISCO_INFO
    mov rbx, disco_info
    int 0x80
    mov bl, 9
    mov cl, 6
    call set_cursor
    mov bl, COR_TEXTO
    call set_cor
    mov rbx, msg_disco_status
    mov rcx, msg_disco_status_fim - msg_disco_status
    call print
    cmp byte [disco_info], 1
    je .ok
    mov rbx, msg_nao
    call print_z
    jmp .tam
.ok:
    mov rbx, msg_sim
    call print_z
.tam:
    mov bl, 10
    mov cl, 6
    call set_cursor
    mov rbx, msg_tamanho
    mov rcx, msg_tamanho_fim - msg_tamanho
    call print
    ; tamanho fixo 16 MB
    mov rbx, msg_16mb
    call print_z
    ret

; ------------------------------------------------------------
; Tela de confirmação
; Saída: AL=1 confirmado, 0 cancelado
; ------------------------------------------------------------
tela_confirmacao:
    call desenhar_tela_base
    mov bl, 4
    mov cl, 10
    call set_cursor
    mov bl, COR_AVISO
    call set_cor
    mov rbx, msg_aviso
    mov rcx, msg_aviso_fim - msg_aviso
    call print

    mov bl, 6
    mov cl, 6
    call set_cursor
    mov bl, COR_TEXTO
    call set_cor
    mov rbx, msg_aviso2
    mov rcx, msg_aviso2_fim - msg_aviso2
    call print
    mov bl, 7
    mov cl, 6
    call set_cursor
    mov rbx, msg_aviso3
    mov rcx, msg_aviso3_fim - msg_aviso3
    call print

    mov bl, 10
    mov cl, 6
    call set_cursor
    mov bl, COR_TITULO
    call set_cor
    mov rbx, msg_confirma
    mov rcx, msg_confirma_fim - msg_confirma
    call print
    call cursor_fora

.loop:
    call ler_tecla
    cmp al, 'S'
    je .sim
    cmp al, 's'
    je .sim
    cmp al, TECLA_ESC
    je .nao
    cmp al, 'N'
    je .nao
    cmp al, 'n'
    je .nao
    jmp .loop
.sim:
    mov al, 1
    ret
.nao:
    xor al, al
    ret

; ------------------------------------------------------------
; Tela de instalação
; ------------------------------------------------------------
tela_instalacao:
    call desenhar_tela_base
    mov bl, 2
    mov cl, 24
    call set_cursor
    mov bl, COR_TITULO
    call set_cor
    mov rbx, msg_instalando
    mov rcx, msg_instalando_fim - msg_instalando
    call print
    mov bl, COR_TEXTO
    call set_cor

    mov rax, SYS_DISCO_INFO
    mov rbx, disco_info
    int 0x80
    cmp byte [disco_info], 1
    je .disco_ok
    mov bl, 6
    mov cl, 6
    call set_cursor
    mov rbx, msg_sem_disco
    call print_z
    jmp .fim_erro

.disco_ok:
    mov bl, 6
    mov cl, 6
    call set_cursor
    mov rbx, msg_prep_disco
    call print_z
    mov bl, 8
    mov cl, 6
    call set_cursor
    mov rbx, msg_copiando
    call print_z
    call cursor_fora

    mov rax, SYS_INSTALAR_SISTEMA_DISCO
    int 0x80
    cmp rax, 0
    jne .erro_inst

    mov bl, 6
    mov cl, 60
    call set_cursor
    mov rbx, msg_ok
    call print_z
    mov bl, 8
    mov cl, 60
    call set_cursor
    mov rbx, msg_ok
    call print_z

    mov bl, 12
    mov cl, 6
    call set_cursor
    mov bl, COR_SUCESSO
    call set_cor
    mov rbx, msg_sucesso
    call print_z
    mov bl, 14
    mov cl, 6
    call set_cursor
    mov bl, COR_TEXTO
    call set_cor
    mov rbx, msg_reinicie
    call print_z
    mov bl, 17
    mov cl, 6
    call set_cursor
    mov bl, 0x70
    call set_cor
    mov rbx, msg_enter_sair
    call print_z
    mov bl, COR_TEXTO
    call set_cor
    call cursor_fora
    ret

.erro_inst:
    mov bl, 12
    mov cl, 6
    call set_cursor
    mov rbx, msg_erro_inst
    call print_z
.fim_erro:
    mov bl, 18
    mov cl, 6
    call set_cursor
    mov rbx, msg_enter_sair
    call print_z
    ret

; ------------------------------------------------------------
; Dados
; ------------------------------------------------------------
opcao_menu: db 0
tamanho_copia: dq 0

disco_info:
    db 0        ; presente
    db 0
    dw 0
    dd 0        ; tamanho mb

msg_titulo: db 'Instalador do MailOS Beta'
msg_titulo_fim:
msg_intro:  db 'Este assistente vai preparar o disco de destino e'
msg_intro_fim:
msg_intro2: db 'instalar os arquivos do MailOS Beta no volume UltraSA.'
msg_intro2_fim:
msg_disco:  db 'Destino: disco interno detectado pelo sistema.'
msg_disco_fim:
msg_ajuda:  db 'Use SETAS para selecionar, ENTER para confirmar, ESC para sair.'
msg_ajuda_fim:

msg_barra_topo:    db '  MailOS Beta - Instalador                                                      '
msg_barra_topo_fim:
msg_barra_rodape:  db '  ESC Sair    ENTER Confirmar    SETAS Selecionar                               '
msg_barra_rodape_fim:
msg_box_top: db '+------------------------------------------------------------------------+'
msg_box_top_fim:
msg_box_bot: db '+------------------------------------------------------------------------+'
msg_box_bot_fim:
msg_linha_vazia: times 80 db ' '

msg_op_continuar: db '  Continuar instalacao  '
msg_op_continuar_fim:
msg_op_cancelar:  db '  Cancelar              '
msg_op_cancelar_fim:

msg_disco_status: db 'Disco detectado: '
msg_disco_status_fim:
msg_sim: db 'SIM', 0
msg_nao: db 'NAO', 0
msg_tamanho: db 'Capacidade estimada: '
msg_tamanho_fim:
msg_16mb: db '16 MB', 0

msg_aviso: db 'ATENCAO - OPERACAO DE FORMATACAO'
msg_aviso_fim:
msg_aviso2: db 'A instalacao vai FORMATAR o disco de destino selecionado e'
msg_aviso2_fim:
msg_aviso3: db 'criar um novo volume UltraSA. Os dados atuais serao apagados.'
msg_aviso3_fim:
msg_confirma: db 'Confirmar instalacao? (S = Sim / N ou ESC = Nao)'
msg_confirma_fim:

msg_instalando: db 'Instalando MailOS Beta...'
msg_instalando_fim:
msg_prep_disco: db '[1/2] Preparando instalacao...', 0
msg_montando:   db '', 0
msg_copiando:   db '[2/2] Gravando o sistema no disco...', 0
msg_copiando_arq: db 'Copiando: ', 0
msg_ok:         db 'OK', 0
msg_sem_disco:  db 'Nenhum disco compativel foi detectado.', 0
msg_erro_fmt:   db 'Erro ao preparar o disco.', 0
msg_erro_mnt:   db 'Erro ao montar o disco.', 0
msg_erro_cp:    db 'Erro ao copiar arquivo para o disco.', 0
msg_bootloader: db '', 0
msg_erro_inst:  db 'Falha na instalacao. Tente novamente.', 0
msg_sucesso:    db 'Instalacao concluida com sucesso.', 0
msg_reinicie:   db 'Reinicie o computador e inicie pelo disco.', 0
msg_enter_sair: db 'Pressione qualquer tecla para sair.', 0
msg_linha_limpa: db '                                                                                '
msg_linha_limpa_fim:

; Lista de arquivos para copiar (terminada por byte 0 extra)
; Nomes devem corresponder aos nomes na ISO (raiz ou PASTA/ARQ)
lista_arquivos:
    db 'NUCLEO', 0
    db 'PROGRAMAS/TERMINAL', 0
    db 'PROGRAMAS/PAC', 0
    db 'INTERFACE/INTERFACE', 0
    db 0

TAM_BUFFER_COPIA equ 32768
buffer_copia: times TAM_BUFFER_COPIA db 0
