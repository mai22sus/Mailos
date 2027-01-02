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
SYS_USA_LISTAR         equ 16
SYS_USA_LER            equ 17
SYS_USA_ESCREVER       equ 18
SYS_USA_CRIAR          equ 19
SYS_USA_MKDIR          equ 20
SYS_USA_REMOVER        equ 21
SYS_USA_COPIAR         equ 22
SYS_USA_INFO           equ 23
SYS_USA_MONTAR         equ 24
SYS_USA_FORMATAR       equ 25
SYS_USA_ISO_LISTAR     equ 26
SYS_USA_ISO_LER        equ 27
SYS_EXECUTAR_INSTALADOR equ 28
SYS_DEFINIR_COR_VGA    equ 29
SYS_POSICIONAR_CURSOR  equ 30
SYS_DISCO_INFO         equ 31
SYS_INSTALAR_BOOT_DISCO equ 32
SYS_INSTALAR_SISTEMA_DISCO equ 33
SYS_DESLIGAR            equ 34
SYS_REINICIAR           equ 35
SYS_OBTER_ORIGEM_BOOT   equ 36
SYS_HARDWARE_RESUMO     equ 37
SYS_MEMORIA_INFO        equ 38
SYS_REDE_INFO           equ 39
SYS_REDE_ENVIAR         equ 40
SYS_REDE_RECEBER        equ 41
SYS_PACOTES_ORIGEM_URL  equ 42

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
    cmp rax, SYS_USA_LISTAR
    je .sys_usa_listar
    cmp rax, SYS_USA_LER
    je .sys_usa_ler
    cmp rax, SYS_USA_ESCREVER
    je .sys_usa_escrever
    cmp rax, SYS_USA_CRIAR
    je .sys_usa_criar
    cmp rax, SYS_USA_MKDIR
    je .sys_usa_mkdir
    cmp rax, SYS_USA_REMOVER
    je .sys_usa_remover
    cmp rax, SYS_USA_COPIAR
    je .sys_usa_copiar
    cmp rax, SYS_USA_INFO
    je .sys_usa_info
    cmp rax, SYS_USA_MONTAR
    je .sys_usa_montar
    cmp rax, SYS_USA_FORMATAR
    je .sys_usa_formatar
    cmp rax, SYS_USA_ISO_LISTAR
    je .sys_usa_iso_listar
    cmp rax, SYS_USA_ISO_LER
    je .sys_usa_iso_ler
    cmp rax, SYS_EXECUTAR_INSTALADOR
    je .sys_executar_instalador
    cmp rax, SYS_DEFINIR_COR_VGA
    je .sys_definir_cor_vga
    cmp rax, SYS_POSICIONAR_CURSOR
    je .sys_posicionar_cursor
    cmp rax, SYS_DISCO_INFO
    je .sys_disco_info
    cmp rax, SYS_INSTALAR_BOOT_DISCO
    je .sys_instalar_boot_disco
    cmp rax, SYS_INSTALAR_SISTEMA_DISCO
    je .sys_instalar_sistema_disco
    cmp rax, SYS_DESLIGAR
    je .sys_desligar
    cmp rax, SYS_REINICIAR
    je .sys_reiniciar
    cmp rax, SYS_OBTER_ORIGEM_BOOT
    je .sys_obter_origem_boot
    cmp rax, SYS_HARDWARE_RESUMO
    je .sys_hardware_resumo
    cmp rax, SYS_MEMORIA_INFO
    je .sys_memoria_info
    cmp rax, SYS_REDE_INFO
    je .sys_rede_info
    cmp rax, SYS_REDE_ENVIAR
    je .sys_rede_enviar
    cmp rax, SYS_REDE_RECEBER
    je .sys_rede_receber
    cmp rax, SYS_PACOTES_ORIGEM_URL
    je .sys_pacotes_origem_url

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
    ; garantir que 0x00400000 está mapeado antes de carregar
    mov rax, 0x00400087
    mov [0x00003010], rax
    mov rax, cr3
    mov cr3, rax
    ; no boot por disco, priorizar disco
    mov rax, [endereco_info_boot]
    cmp dword [rax + 44], 0xB007D15C
    je .exec_iface_disco_primeiro
    call carregar_interface_da_iso
    jnc .exec_iface_ok
    call carregar_interface_do_disco
    jc .exec_erro
    jmp .exec_iface_ok
.exec_iface_disco_primeiro:
    call carregar_interface_do_disco
    jnc .exec_iface_ok
    call carregar_interface_da_iso
    jc .exec_erro
.exec_iface_ok:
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

.sys_executar_instalador:
    ; garantir que 0x00400000 está mapeado antes de carregar
    mov rax, 0x00400087
    mov [0x00003010], rax
    mov rax, cr3
    mov cr3, rax
    mov rax, [endereco_info_boot]
    cmp dword [rax + 44], 0xB007D15C
    je .exec_inst_disco_primeiro
    call carregar_instalador_da_iso
    jnc .exec_inst_ok
    call carregar_instalador_do_disco
    jc .exec_erro
    jmp .exec_inst_ok
.exec_inst_disco_primeiro:
    call carregar_instalador_do_disco
    jnc .exec_inst_ok
    call carregar_instalador_da_iso
    jc .exec_erro
.exec_inst_ok:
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
    ; iretq para instalador (ring 3)
    push qword SELETOR_DADOS_USUARIO
    push qword PILHA_USUARIO_TOPO
    pushfq
    pop rbx
    or rbx, 0x200
    push rbx
    push qword SELETOR_CODIGO_USUARIO
    push qword ENDERECO_CARREGAMENTO_INTERFACE
    iretq

.sys_definir_cor_vga:
    ; RBX = atributo VGA
    mov al, bl
    mov [cor_atributo_vga_atual], al
    xor rax, rax
    jmp .retorno

.sys_posicionar_cursor:
    ; RBX = linha, RCX = coluna
    mov al, bl
    mov [cursor_linha], al
    mov al, cl
    mov [cursor_coluna], al
    call video_atualizar_cursor_hardware
    xor rax, rax
    jmp .retorno

.sys_disco_info:
    ; RBX = ptr struct: u8 presente, u8 pad, u16 pad, u32 tamanho_mb
    ; Inicializa ATA sob demanda (somente quando solicitada info/instalação)
    call ata_inicializar
    mov rdi, rbx
    mov al, [ata_presente]
    mov [rdi], al
    mov byte [rdi+1], 0
    mov word [rdi+2], 0
    mov dword [rdi+4], 16      ; disco.img 16MB (fixo para este projeto)
    xor rax, rax
    jmp .retorno

.sys_instalar_boot_disco:
    call ultrasa_instalar_boot_disco
    jc .usa_erro
    xor rax, rax
    jmp .retorno

.sys_instalar_sistema_disco:
    call ultrasa_instalar_sistema_disco
    jc .usa_erro
    xor rax, rax
    jmp .retorno

.sys_sair_programa:
    mov rsp, 0x0009F000
    jmp retornar_para_terminal

.sys_carregar_arquivo:
    ; RBX = ptr struct: [dir_ptr:8][dir_len:4][pad:4][file_ptr:8][file_len:4][pad:4][dest:8][max_size:4][pad:4]
    ; No boot por disco, ISO pode não estar inicializada: tenta fallback por setores (logo)
    mov rax, [endereco_info_boot]
    cmp dword [rax + 44], 0xB007D15C
    jne .carregar_arquivo_iso
    cmp dword [lba_raiz_kernel], 0
    jne .carregar_arquivo_iso
    ; fallback: carregar logo.jpg do disco (LBA 1536)
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    call ata_inicializar
    cmp byte [ata_presente], 1
    jne .logo_erro
    mov rdi, rbx
    mov r8, [rdi + 32]      ; dest
    mov r9d, 332            ; setores (~170KB)
    mov eax, 1536           ; LBA logo
.logo_loop:
    cmp r9d, 0
    je .logo_ok
    mov rdi, r8
    push rax
    call ata_ler_setor
    jc .logo_erro_pop
    pop rax
    add r8, 512
    inc eax
    dec r9d
    jmp .logo_loop
.logo_erro_pop:
    pop rax
.logo_erro:
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    xor rax, rax
    jmp .retorno
.logo_ok:
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    mov rax, 168978
    jmp .retorno
.carregar_arquivo_iso:
    mov rdi, rbx
    call iso_carregar_arquivo_por_struct
    jmp .retorno

.sys_usa_listar:
    ; RBX=buf, RCX=max
    mov rdi, rbx
    ; RCX já é max
    call ultrasa_listar
    jmp .retorno

.sys_usa_ler:
    ; RBX=nome, RCX=buf, RDX=max
    mov rsi, rbx
    mov rdi, rcx
    mov rcx, rdx
    call ultrasa_ler_arquivo
    jmp .retorno

.sys_usa_escrever:
    ; RBX=nome, RCX=buf, RDX=tamanho
    mov rsi, rbx
    mov rdi, rcx
    mov rcx, rdx
    call ultrasa_escrever_arquivo
    jc .usa_erro
    xor rax, rax
    jmp .retorno

.sys_usa_criar:
    ; RBX=nome
    mov rsi, rbx
    mov dl, ULTRASA_TIPO_ARQUIVO
    call ultrasa_criar_entrada
    jc .usa_erro
    xor rax, rax
    jmp .retorno

.sys_usa_mkdir:
    ; RBX=nome
    mov rsi, rbx
    mov dl, ULTRASA_TIPO_DIRETORIO
    call ultrasa_criar_entrada
    jc .usa_erro
    xor rax, rax
    jmp .retorno

.sys_usa_remover:
    ; RBX=nome
    mov rsi, rbx
    call ultrasa_remover
    jc .usa_erro
    xor rax, rax
    jmp .retorno

.sys_usa_copiar:
    ; RBX=src, RCX=dst (copia dentro do UltraSA)
    mov r8, rcx             ; salvar dst
    mov rsi, rbx
    lea rdi, [ultrasa_copia_buffer]
    mov rcx, ULTRASA_COPIA_MAX
    call ultrasa_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .usa_erro
    mov rdx, rax            ; tamanho
    mov rsi, r8             ; dst
    lea rdi, [ultrasa_copia_buffer]
    mov rcx, rdx
    call ultrasa_escrever_arquivo
    jc .usa_erro
    xor rax, rax
    jmp .retorno

.sys_usa_info:
    ; RBX=buf, RCX=max
    mov rdi, rbx
    call ultrasa_info
    jmp .retorno

.sys_usa_montar:
    ; RBX=tipo (1=RAM,2=DISCO)
    cmp bl, ULTRASA_DEV_RAM
    je .montar_ram
    cmp bl, ULTRASA_DEV_DISCO
    je .montar_disco
    jmp .usa_erro
.montar_ram:
    mov byte [ultrasa_dispositivo_atual], ULTRASA_DEV_RAM
    call ultrasa_montar
    jc .usa_erro
    xor rax, rax
    jmp .retorno
.montar_disco:
    call storage_disco_inicializar
    cmp byte [ata_presente], 1
    jne .usa_erro
    mov byte [ultrasa_dispositivo_atual], ULTRASA_DEV_DISCO
    call ultrasa_montar
    jc .usa_erro
    xor rax, rax
    jmp .retorno

.sys_usa_formatar:
    ; RBX=tipo
    cmp bl, ULTRASA_DEV_RAM
    je .fmt_ram
    cmp bl, ULTRASA_DEV_DISCO
    je .fmt_disco
    jmp .usa_erro
.fmt_ram:
    call ultrasa_formatar_ram
    mov byte [ultrasa_montado], 1
    xor rax, rax
    jmp .retorno
.fmt_disco:
    call storage_disco_inicializar
    cmp byte [ata_presente], 1
    jne .usa_erro
    mov byte [ultrasa_dispositivo_atual], ULTRASA_DEV_DISCO
    ; formatar disco com layout simples
    call ultrasa_formatar_disco
    jc .usa_erro
    xor rax, rax
    jmp .retorno

.sys_usa_iso_listar:
    mov rdi, rbx
    call ultrasa_iso_listar
    jmp .retorno

.sys_usa_iso_ler:
    ; RBX=nome, RCX=buf, RDX=max
    mov rsi, rbx
    mov rdi, rcx
    mov rcx, rdx
    call ultrasa_iso_ler_arquivo
    jmp .retorno

.sys_obter_origem_boot:
    ; RAX = 1 se boot por disco, 0 caso contrário
    mov rax, [endereco_info_boot]
    cmp dword [rax + 44], 0xB007D15C
    jne .origem_iso
    mov rax, 1
    jmp .retorno
.origem_iso:
    xor rax, rax
    jmp .retorno

.sys_hardware_resumo:
    ; RBX = buffer, RCX = tamanho max
    ; retorna RAX = bytes escritos
    call hardware_obter_resumo
    jmp .retorno

.sys_memoria_info:
    ; RBX = ponteiro para struct (32 bytes)
    ; +0 u64 total_kb, +8 u64 usable_kb, +16 u64 limite_bytes, +24 u64 alocado_bytes
    mov rdi, rbx
    mov rax, [hw_memoria_total_kb]
    mov [rdi + 0], rax
    mov rax, [hw_memoria_usable_kb]
    mov [rdi + 8], rax
    mov rax, [memoria_limite_superior]
    mov [rdi + 16], rax
    mov rax, [total_alocado]
    mov [rdi + 24], rax
    xor rax, rax
    jmp .retorno

.sys_rede_info:
    ; RBX=buffer, RCX=tam
    call rede_obter_info
    jmp .retorno

.sys_rede_enviar:
    ; RBX=buffer, RCX=tamanho
    mov rsi, rbx
    call rede_enviar_frame
    jmp .retorno

.sys_rede_receber:
    ; RBX=buffer, RCX=max
    mov rdi, rbx
    call rede_receber_frame
    jmp .retorno

.sys_pacotes_origem_url:
    ; RBX=buffer, RCX=tam
    call rede_obter_origem_pacotes
    jmp .retorno

.sys_desligar:
    cli
    ; Tenta desligamento via ACPI/PM (compatível com QEMU/Bochs)
    mov dx, 0x604
    mov ax, 0x2000
    out dx, ax
    mov dx, 0xB004
    mov ax, 0x2000
    out dx, ax
    mov dx, 0x4004
    mov ax, 0x3400
    out dx, ax
.halt_desligar:
    hlt
    jmp .halt_desligar

.sys_reiniciar:
    cli
    ; Reinício via controlador de teclado 8042
    mov ecx, 0x10000
.wait_kbd_reboot:
    in al, 0x64
    test al, 2
    jz .kbd_reboot_ok
    loop .wait_kbd_reboot
.kbd_reboot_ok:
    mov al, 0xFE
    out 0x64, al
    ; Fallback: triple fault
    lidt [rel idt_nula_desligar]
    int 0x03
.halt_reiniciar:
    hlt
    jmp .halt_reiniciar

.usa_erro:
    mov rax, 0xFFFFFFFFFFFFFFFF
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

idt_nula_desligar:
    dw 0
    dq 0
