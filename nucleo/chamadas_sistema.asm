; ============================================================
; Módulo de chamadas de sistema
; Interface: int 0x80
; Convenção:
;   RAX = número da chamada
;   RBX, RCX, RDX, RSI, RDI = argumentos
;   Retorno: RAX
; Chamadas:
;   1 = SYS_ESCREVER_CARACTERE  (RBX = caractere)
;   2 = SYS_ESCREVER_TEXTO       (RBX = endereço, RCX = tamanho)
;   3 = SYS_LER_TECLA            (retorna caractere em RAX)
;   4 = SYS_HA_TECLA             (retorna 1 se há tecla, 0 se não)
;   5 = SYS_LIMPAR_TELA
;   6 = SYS_SAIR
;   7 = SYS_EXECUTAR_INTERFACE   (carrega e executa /interface/INTERFACE)
;   8 = SYS_SAIR_PROGRAMA        (retorna ao terminal)
;   9 = SYS_OBTER_FB_INFO        (RBX = ponteiro para struct)
;  10 = SYS_ATIVAR_GRAFICO
;  11 = SYS_DESATIVAR_GRAFICO
; ============================================================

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
SYS_MOUSE_INICIALIZAR  equ 12
SYS_MOUSE_OBTER_ESTADO equ 13
SYS_MOUSE_FINALIZAR    equ 14
SYS_CARREGAR_ARQUIVO   equ 15

chamadas_sistema_inicializar:
    ret

; ------------------------------------------------------------
; Handler int 0x80
; ------------------------------------------------------------
isr_syscall_80:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push rbp
    push r8
    push r9
    push r10
    push r11
    mov r10, rax

    mov ax, ds
    push rax
    mov ax, es
    push rax

    mov ax, SELETOR_DADOS_NUCLEO
    mov ds, ax
    mov es, ax

    mov rax, r10

    cmp rax, SYS_ESCREVER_CARACTERE
    je .sys_escrever_caractere
    cmp rax, SYS_ESCREVER_TEXTO
    je .sys_escrever_texto
    cmp rax, SYS_LER_TECLA
    je .sys_ler_tecla
    cmp rax, SYS_HA_TECLA
    je .sys_ha_tecla
    cmp rax, SYS_LIMPAR_TELA
    je .sys_limpar_tela
    cmp rax, SYS_SAIR
    je .sys_sair
    cmp rax, SYS_EXECUTAR_INTERFACE
    je .sys_executar_interface
    cmp rax, SYS_SAIR_PROGRAMA
    je .sys_sair_programa
    cmp rax, SYS_OBTER_FB_INFO
    je .sys_obter_fb_info
    cmp rax, SYS_ATIVAR_GRAFICO
    je .sys_ativar_grafico
    cmp rax, SYS_DESATIVAR_GRAFICO
    je .sys_desativar_grafico
    cmp rax, SYS_MOUSE_INICIALIZAR
    je .sys_mouse_inicializar
    cmp rax, SYS_MOUSE_OBTER_ESTADO
    je .sys_mouse_obter_estado
    cmp rax, SYS_MOUSE_FINALIZAR
    je .sys_mouse_finalizar
    cmp rax, SYS_CARREGAR_ARQUIVO
    je .sys_carregar_arquivo

    mov rax, 0xFFFFFFFFFFFFFFFF
    jmp .retorno

.sys_escrever_caractere:
    mov al, bl
    call video_escrever_caractere
    xor rax, rax
    jmp .retorno

.sys_escrever_texto:
    mov rsi, rbx
    call video_escrever_texto_tamanho
    xor rax, rax
    jmp .retorno

.sys_ler_tecla:
    call teclado_ler_caractere
    movzx rax, al
    jmp .retorno

.sys_ha_tecla:
    call teclado_ha_tecla
    movzx rax, al
    jmp .retorno

.sys_limpar_tela:
    call video_inicializar
    xor rax, rax
    jmp .retorno

.sys_ativar_grafico:
    call grafico_ativar_framebuffer
    xor rax, rax
    jmp .retorno

.sys_desativar_grafico:
    call grafico_desativar_framebuffer
    call video_inicializar
    xor rax, rax
    jmp .retorno

.sys_mouse_inicializar:
    ; RBX = largura, RCX = altura
    call mouse_driver_inicializar
    jmp .retorno

.sys_mouse_obter_estado:
    ; RBX = ponteiro struct
    call mouse_obter_estado
    xor rax, rax
    jmp .retorno

.sys_mouse_finalizar:
    call mouse_driver_finalizar
    xor rax, rax
    jmp .retorno

.sys_obter_fb_info:
    ; RBX = ponteiro de estrutura no espaço do usuário
    ; struct: u64 addr, u32 pitch, u32 width, u32 height, u8 bpp, u8 red_pos, u8 red_size, u8 green_pos, u8 green_size, u8 blue_pos, u8 blue_size, u8 reservado
    mov rdi, rbx
    mov rax, [fb_endereco]
    mov [rdi + 0], rax
    mov eax, [fb_pitch]
    mov [rdi + 8], eax
    mov eax, [fb_largura]
    mov [rdi + 12], eax
    mov eax, [fb_altura]
    mov [rdi + 16], eax
    mov al, [fb_bpp]
    mov [rdi + 20], al
    mov al, [fb_vermelho_pos]
    mov [rdi + 21], al
    mov al, [fb_vermelho_tam]
    mov [rdi + 22], al
    mov al, [fb_verde_pos]
    mov [rdi + 23], al
    mov al, [fb_verde_tam]
    mov [rdi + 24], al
    mov al, [fb_azul_pos]
    mov [rdi + 25], al
    mov al, [fb_azul_tam]
    mov [rdi + 26], al
    movzx eax, byte [fb_disponivel]
    mov [rdi + 27], al
    xor rax, rax
    jmp .retorno

.sys_executar_interface:
    call carregar_interface_da_iso
    jc .exec_erro
    ; resetar pilha do kernel e saltar para interface
    mov rsp, 0x0009F000
    ; mapear user
    or qword [0x00001000], 0x00000004
    or qword [0x00002000], 0x00000004
    mov rax, 0x00200087
    mov [0x00003008], rax
    mov rax, 0x00400087
    mov [0x00003010], rax
    mov rax, cr3
    mov cr3, rax
    ; iretq para interface (IOPL=3 para permitir acesso a portas PS/2 no modo usuário)
    push qword SELETOR_DADOS_USUARIO
    push qword PILHA_USUARIO_TOPO
    pushfq
    pop rbx
    or rbx, 0x3200          ; IF=1 + IOPL=3
    push rbx
    push qword SELETOR_CODIGO_USUARIO
    push qword ENDERECO_CARREGAMENTO_INTERFACE
    iretq
.exec_erro:
    mov rax, 1
    jmp .retorno

.sys_sair_programa:
    mov rsp, 0x0009F000
    jmp retornar_para_terminal

.sys_carregar_arquivo:
    ; RBX = ptr struct: [dir_ptr:8][dir_len:4][pad:4][file_ptr:8][file_len:4][pad:4][dest:8][max_size:4][pad:4]
    mov rdi, rbx
    call iso_carregar_arquivo_por_struct
    jmp .retorno

.sys_sair:
    mov rsi, mensagem_terminal_finalizado
    call video_escrever_texto
    cli
.parar:
    hlt
    jmp .parar

.retorno:
    mov r11, rax
    pop rax
    mov es, ax
    pop rax
    mov ds, ax
    mov rax, r11
    pop r11
    pop r10
    pop r9
    pop r8
    pop rbp
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    iretq
