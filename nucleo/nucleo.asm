; ============================================================
; MailOS Beta
; Núcleo híbrido (x86_64) - MailOS
; Arquivo: nucleo/nucleo.asm
; Ponto de entrada do núcleo. Inicializa subsistemas e carrega o terminal.
; ============================================================

BITS 64
ORG 0x00100000

%define ENDERECO_INFO_INICIALIZACAO 0x00009000
%define ENDERECO_CARREGAMENTO_TERMINAL 0x00200000
%define PILHA_NUCLEO_TOPO 0x0009F000

inicio_nucleo:
    cli
    cld

    ; Salvar ponteiro de informações de boot (RDI passado pelo carregador)
    mov [endereco_info_boot], rdi

    ; Configurar pilha do núcleo
    mov rsp, PILHA_NUCLEO_TOPO
    xor rbp, rbp

    ; Inicializar subsistema de vídeo
    call video_inicializar
    call vga_salvar_fonte_8x16
    mov rsi, mensagem_nucleo_iniciado
    call video_escrever_texto

    ; Inicializar GDT própria do núcleo
    mov rsi, mensagem_iniciando_gdt
    call video_escrever_texto
    call gdt_inicializar

    ; Detectar hardware (E820, PCI, drivers)
    call hardware_inicializar

    ; Inicializar memória
    mov rsi, mensagem_iniciando_memoria
    call video_escrever_texto
    call memoria_inicializar

    ; Inicializar interrupções (IDT + PIC)
    mov rsi, mensagem_iniciando_interrupcoes
    call video_escrever_texto
    call interrupcoes_inicializar

    ; Inicializar timer (PIT)
    call timer_inicializar

    ; Inicializar teclado
    mov rsi, mensagem_iniciando_teclado
    call video_escrever_texto
    call teclado_inicializar

    ; Inicializar buffer do mouse (bytes crus via IRQ12)
    call mouse_kernel_inicializar

    ; Inicializar chamadas de sistema
    mov rsi, mensagem_iniciando_syscalls
    call video_escrever_texto
    call chamadas_sistema_inicializar

    ; Inicializar rede (base)
    call rede_inicializar

    ; Inicializar pilha TCP/IP + TLS/HTTPS (base)
    call tcpip_inicializar
    call tls_https_inicializar

    ; Inicializar UltraSA (sistema de arquivos)
    call ultrasa_inicializar
    call storage_diagnostico_boot

    ; Se boot por disco, terminal já foi carregado pelo stage2
    mov rax, [endereco_info_boot]
    cmp dword [rax + 44], 0xB007D15C
    je .boot_disco

    ; Carregar e iniciar terminal a partir da ISO9660
    mov rsi, mensagem_carregando_terminal
    call video_escrever_texto
    call carregar_terminal_da_iso
    jmp .pos_boot

.boot_disco:
    mov rsi, mensagem_boot_disco
    call video_escrever_texto
    call iniciar_terminal_usuario

.pos_boot:

    ; Se retornar, algo deu errado
    mov rsi, mensagem_terminal_finalizado
    call video_escrever_texto

.parar:
    cli
    hlt
    jmp .parar

; ------------------------------------------------------------
; Dados globais do núcleo
; ------------------------------------------------------------
endereco_info_boot: dq 0

mensagem_nucleo_iniciado:      db 'MailOS Nucleo: inicializando...', 10, 0
mensagem_iniciando_gdt:        db 'MailOS Nucleo: configurando GDT...', 10, 0
mensagem_iniciando_memoria:    db 'MailOS Nucleo: inicializando memoria...', 10, 0
mensagem_iniciando_interrupcoes: db 'MailOS Nucleo: configurando interrupcoes...', 10, 0
mensagem_iniciando_teclado:    db 'MailOS Nucleo: inicializando teclado...', 10, 0
mensagem_iniciando_syscalls:   db 'MailOS Nucleo: configurando chamadas de sistema...', 10, 0
mensagem_carregando_terminal:  db 'MailOS Nucleo: carregando terminal da ISO9660...', 10, 0
mensagem_boot_disco:           db 'MailOS Nucleo: boot por disco detectado.', 10, 0
mensagem_terminal_finalizado:  db 'MailOS Nucleo: terminal finalizado. Sistema parado.', 10, 0
mensagem_erro_terminal:        db 'ERRO: TERMINAL nao encontrado na ISO.', 10, 0
mensagem_erro_disco_nucleo:    db 'ERRO: falha ao ler disco no nucleo.', 10, 0

; ------------------------------------------------------------
; Inclusões de módulos do núcleo
; ------------------------------------------------------------
%include "nucleo/video.asm"
%include "nucleo/hardware.asm"
%include "nucleo/memoria.asm"
%include "nucleo/timer.asm"
%include "nucleo/gdt.asm"
%include "nucleo/interrupcoes.asm"
%include "nucleo/teclado.asm"
%include "nucleo/mouse.asm"
%include "nucleo/chamadas_sistema.asm"
%include "nucleo/disco_iso9660.asm"
%include "nucleo/carregador_terminal.asm"
%include "nucleo/ahci.asm"
%include "nucleo/rede.asm"
%include "nucleo/tcpip.asm"
%include "nucleo/crypto.asm"
%include "nucleo/aes.asm"
%include "nucleo/x509.asm"
%include "nucleo/rsa_ecc.asm"
%include "nucleo/tls_https.asm"
%include "nucleo/ultrasa.asm"
%include "nucleo/pacman.asm"
