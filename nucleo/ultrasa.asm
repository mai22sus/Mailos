; ============================================================
; UltraSA (Ultra Sistema de Arquivos) - MailOS
; Sistema de arquivos próprio com backends:
;   - RAM (volátil)
;   - Disco ATA PIO (persistente)
;   - ISO9660 (leitura/compatibilidade)
; ============================================================

; Constantes
ULTRASA_MAGIC0           equ 'U'
ULTRASA_MAGIC1           equ 'L'
ULTRASA_MAGIC2           equ 'T'
ULTRASA_MAGIC3           equ 'R'
ULTRASA_MAGIC4           equ 'A'
ULTRASA_MAGIC5           equ 'S'
ULTRASA_MAGIC6           equ 'A'
ULTRASA_MAGIC7           equ '1'

ULTRASA_VERSAO           equ 1
ULTRASA_TAMANHO_BLOCO    equ 1024
ULTRASA_BLOCOS_RAM       equ 256          ; 256 KB
ULTRASA_MAX_ENTRADAS     equ 64
ULTRASA_TAM_ENTRADA      equ 64
ULTRASA_NOME_MAX         equ 32

ULTRASA_TIPO_LIVRE       equ 0
ULTRASA_TIPO_ARQUIVO     equ 1
ULTRASA_TIPO_DIRETORIO   equ 2

; Tipos de dispositivo/backend
ULTRASA_DEV_NENHUM       equ 0
ULTRASA_DEV_RAM          equ 1
ULTRASA_DEV_DISCO        equ 2
ULTRASA_DEV_ISO9660      equ 3

; Backends de armazenamento em disco (seleção interna)
STORAGE_BACKEND_NENHUM   equ 0
STORAGE_BACKEND_ATA_PIO  equ 1
STORAGE_BACKEND_AHCI     equ 2
STORAGE_BACKEND_NVME     equ 3
STORAGE_BACKEND_VIRTIO   equ 4
STORAGE_BACKEND_USBMSD   equ 5

; Endereço do disco RAM (supervisor, dentro dos primeiros 2MB)
ULTRASA_RAM_BASE         equ 0x00180000
ULTRASA_RAM_TAMANHO      equ (ULTRASA_BLOCOS_RAM * ULTRASA_TAMANHO_BLOCO)

; ATA PIO (primário)
ATA_PRIMARIO_BASE        equ 0x1F0
ATA_PRIMARIO_CTRL        equ 0x3F6
ATA_SR_BSY               equ 0x80
ATA_SR_DRDY              equ 0x40
ATA_SR_DRQ               equ 0x08
ATA_SR_ERR               equ 0x01

; Offset do volume UltraSA no disco (setores). Reserva 1MB para boot raw.
ULTRASA_DISCO_BASE_LBA   equ 2048

; ------------------------------------------------------------
; Estado global
; ------------------------------------------------------------
ultrasa_dispositivo_atual:      db ULTRASA_DEV_RAM
ultrasa_montado:                db 0
ultrasa_iso_montado:            db 0

; Superbloco em memória (cópia de trabalho)
ultrasa_sb_magic:               db 0,0,0,0,0,0,0,0
ultrasa_sb_versao:              dw 0
ultrasa_sb_tamanho_bloco:       dw 0
ultrasa_sb_total_blocos:        dd 0
ultrasa_sb_blocos_livres:       dd 0
ultrasa_sb_inicio_bitmap:       dd 0
ultrasa_sb_inicio_raiz:         dd 0
ultrasa_sb_blocos_raiz:         dd 0
ultrasa_sb_inicio_dados:        dd 0
ultrasa_sb_nome_volume:         times 32 db 0

; Buffer de bloco (1024 bytes)
ultrasa_buffer_bloco:           times 1024 db 0
; Buffer auxiliar para caminho/nome
ultrasa_nome_tmp:               times 48 db 0
ultrasa_caminho_tmp:            times 128 db 0

; Informações ATA
ata_presente:                   db 0
ata_ja_inicializado:            db 0
ata_drive:                      db 0xE0    ; master LBA

; Backend de disco selecionado
storage_backend_disco:          db STORAGE_BACKEND_NENHUM
storage_backend_nome:           db 'nenhum',0,0,0,0,0,0,0,0,0,0

; ISO9660 (compatibilidade de leitura)
ultrasa_iso_lba_raiz:           dd 0
ultrasa_iso_tamanho_raiz:       dd 0

; Mensagens
msg_ultrasa_init:               db 'MailOS Nucleo: inicializando UltraSA...', 10, 0
msg_ultrasa_ram_ok:             db 'MailOS Nucleo: UltraSA (RAM) montado.', 10, 0
msg_ultrasa_disco_ok:           db 'MailOS Nucleo: UltraSA (Disco) montado.', 10, 0
msg_ultrasa_disco_nao:          db 'MailOS Nucleo: UltraSA disco nao encontrado, usando RAM.', 10, 0
msg_ultrasa_iso_ok:             db 'MailOS Nucleo: ISO9660 disponivel (leitura).', 10, 0
msg_storage_ata:                db 'MailOS Nucleo: Storage disco ATA PIO pronto.', 10, 0
msg_storage_ahci:               db 'MailOS Nucleo: Storage disco AHCI pronto.', 10, 0
msg_storage_none:               db 'MailOS Nucleo: Nenhum disco persistente ativo (RAM/ISO disponiveis).', 10, 0
msg_storage_detectado:          db 'MailOS Nucleo: Controladores storage detectados (driver I/O pendente para alguns).', 10, 0

; ------------------------------------------------------------
; storage_diagnostico_boot
; Mostra estado de storage/controladores (sem ativar I/O destrutivo).
; ------------------------------------------------------------
storage_diagnostico_boot:
    push rsi
    cmp byte [storage_backend_disco], STORAGE_BACKEND_ATA_PIO
    je .ata
    cmp byte [storage_backend_disco], STORAGE_BACKEND_AHCI
    je .ahci
    mov rsi, msg_storage_none
    call video_escrever_texto
    ; se PCI detectou controladores sem backend ativo
    cmp byte [hw_drv_ahci], 1
    je .detectado
    cmp byte [hw_drv_nvme], 1
    je .detectado
    cmp byte [hw_drv_virtio_blk], 1
    je .detectado
    jmp .fim
.detectado:
    mov rsi, msg_storage_detectado
    call video_escrever_texto
    jmp .fim
.ata:
    mov rsi, msg_storage_ata
    call video_escrever_texto
    jmp .fim
.ahci:
    mov rsi, msg_storage_ahci
    call video_escrever_texto
.fim:
    pop rsi
    ret

; ------------------------------------------------------------
; ultrasa_inicializar
; Inicializa UltraSA em RAM (volátil).
; NÃO toca no disco ATA no boot; disco só é usado sob demanda (instalação).
; ------------------------------------------------------------
ultrasa_inicializar:
    push rax
    push rbx
    push rcx
    push rsi

    mov rsi, msg_ultrasa_init
    call video_escrever_texto

    ; Preparar ISO9660 (leitura) - ATAPI/CD, não disco ATA
    call ultrasa_iso_preparar

    ; Sempre iniciar em RAM no boot
    mov byte [ultrasa_dispositivo_atual], ULTRASA_DEV_RAM
    call ultrasa_formatar_ram
    mov byte [ultrasa_montado], 1
    mov rsi, msg_ultrasa_ram_ok
    call video_escrever_texto

.fim:
    pop rsi
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_formatar_ram
; Formata o volume UltraSA na RAM.
; ------------------------------------------------------------
ultrasa_formatar_ram:
    push rax
    push rcx
    push rdi

    mov byte [ultrasa_dispositivo_atual], ULTRASA_DEV_RAM

    ; Zerar area RAM
    mov rdi, ULTRASA_RAM_BASE
    mov rcx, ULTRASA_RAM_TAMANHO / 8
    xor rax, rax
    rep stosq

    ; Montar superbloco em memória
    mov byte [ultrasa_sb_magic + 0], ULTRASA_MAGIC0
    mov byte [ultrasa_sb_magic + 1], ULTRASA_MAGIC1
    mov byte [ultrasa_sb_magic + 2], ULTRASA_MAGIC2
    mov byte [ultrasa_sb_magic + 3], ULTRASA_MAGIC3
    mov byte [ultrasa_sb_magic + 4], ULTRASA_MAGIC4
    mov byte [ultrasa_sb_magic + 5], ULTRASA_MAGIC5
    mov byte [ultrasa_sb_magic + 6], ULTRASA_MAGIC6
    mov byte [ultrasa_sb_magic + 7], ULTRASA_MAGIC7
    mov word [ultrasa_sb_versao], ULTRASA_VERSAO
    mov word [ultrasa_sb_tamanho_bloco], ULTRASA_TAMANHO_BLOCO
    mov dword [ultrasa_sb_total_blocos], ULTRASA_BLOCOS_RAM
    mov dword [ultrasa_sb_inicio_bitmap], 1
    mov dword [ultrasa_sb_inicio_raiz], 2
    mov dword [ultrasa_sb_blocos_raiz], 4      ; 4 blocos = 64 entradas * 64 bytes
    mov dword [ultrasa_sb_inicio_dados], 6
    mov dword [ultrasa_sb_blocos_livres], ULTRASA_BLOCOS_RAM - 6

    ; Nome do volume
    mov rdi, ultrasa_sb_nome_volume
    mov rax, 'MAILOS'
    mov [rdi], rax
    mov byte [rdi + 6], 0

    ; Escrever superbloco no bloco 0
    call ultrasa_sb_para_buffer
    xor eax, eax                ; bloco 0
    call ultrasa_escrever_bloco

    ; Inicializar bitmap (bloco 1): marcar blocos 0-5 como usados
    call ultrasa_zerar_buffer
    mov byte [ultrasa_buffer_bloco], 0x3F      ; bits 0-5 = 0011 1111
    mov eax, 1
    call ultrasa_escrever_bloco

    ; Zerar diretório raiz (blocos 2-5)
    call ultrasa_zerar_buffer
    mov eax, 2
    call ultrasa_escrever_bloco
    mov eax, 3
    call ultrasa_escrever_bloco
    mov eax, 4
    call ultrasa_escrever_bloco
    mov eax, 5
    call ultrasa_escrever_bloco

    pop rdi
    pop rcx
    pop rax
    ret
; ------------------------------------------------------------
; Helpers de buffer/superbloco
; ------------------------------------------------------------
ultrasa_zerar_buffer:
    push rax
    push rcx
    push rdi
    lea rdi, [ultrasa_buffer_bloco]
    mov rcx, ULTRASA_TAMANHO_BLOCO / 8
    xor rax, rax
    rep stosq
    pop rdi
    pop rcx
    pop rax
    ret

ultrasa_sb_para_buffer:
    push rax
    push rcx
    push rsi
    push rdi
    call ultrasa_zerar_buffer
    lea rdi, [ultrasa_buffer_bloco]
    ; magic
    mov al, [ultrasa_sb_magic]
    mov [rdi + 0], al
    mov al, [ultrasa_sb_magic+1]
    mov [rdi + 1], al
    mov al, [ultrasa_sb_magic+2]
    mov [rdi + 2], al
    mov al, [ultrasa_sb_magic+3]
    mov [rdi + 3], al
    mov al, [ultrasa_sb_magic+4]
    mov [rdi + 4], al
    mov al, [ultrasa_sb_magic+5]
    mov [rdi + 5], al
    mov al, [ultrasa_sb_magic+6]
    mov [rdi + 6], al
    mov al, [ultrasa_sb_magic+7]
    mov [rdi + 7], al
    mov ax, [ultrasa_sb_versao]
    mov [rdi + 8], ax
    mov ax, [ultrasa_sb_tamanho_bloco]
    mov [rdi + 10], ax
    mov eax, [ultrasa_sb_total_blocos]
    mov [rdi + 12], eax
    mov eax, [ultrasa_sb_blocos_livres]
    mov [rdi + 16], eax
    mov eax, [ultrasa_sb_inicio_bitmap]
    mov [rdi + 20], eax
    mov eax, [ultrasa_sb_inicio_raiz]
    mov [rdi + 24], eax
    mov eax, [ultrasa_sb_blocos_raiz]
    mov [rdi + 28], eax
    mov eax, [ultrasa_sb_inicio_dados]
    mov [rdi + 32], eax
    ; nome volume (32 bytes)
    lea rsi, [ultrasa_sb_nome_volume]
    lea rdi, [ultrasa_buffer_bloco + 36]
    mov rcx, 32
.copia_nome:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copia_nome
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

ultrasa_buffer_para_sb:
    push rax
    push rcx
    push rsi
    push rdi
    lea rsi, [ultrasa_buffer_bloco]
    mov al, [rsi+0]
    mov [ultrasa_sb_magic+0], al
    mov al, [rsi+1]
    mov [ultrasa_sb_magic+1], al
    mov al, [rsi+2]
    mov [ultrasa_sb_magic+2], al
    mov al, [rsi+3]
    mov [ultrasa_sb_magic+3], al
    mov al, [rsi+4]
    mov [ultrasa_sb_magic+4], al
    mov al, [rsi+5]
    mov [ultrasa_sb_magic+5], al
    mov al, [rsi+6]
    mov [ultrasa_sb_magic+6], al
    mov al, [rsi+7]
    mov [ultrasa_sb_magic+7], al
    mov ax, [rsi+8]
    mov [ultrasa_sb_versao], ax
    mov ax, [rsi+10]
    mov [ultrasa_sb_tamanho_bloco], ax
    mov eax, [rsi+12]
    mov [ultrasa_sb_total_blocos], eax
    mov eax, [rsi+16]
    mov [ultrasa_sb_blocos_livres], eax
    mov eax, [rsi+20]
    mov [ultrasa_sb_inicio_bitmap], eax
    mov eax, [rsi+24]
    mov [ultrasa_sb_inicio_raiz], eax
    mov eax, [rsi+28]
    mov [ultrasa_sb_blocos_raiz], eax
    mov eax, [rsi+32]
    mov [ultrasa_sb_inicio_dados], eax
    lea rsi, [ultrasa_buffer_bloco + 36]
    lea rdi, [ultrasa_sb_nome_volume]
    mov rcx, 32
.copia:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copia
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

ultrasa_validar_magic:
    cmp byte [ultrasa_sb_magic+0], ULTRASA_MAGIC0
    jne .nao
    cmp byte [ultrasa_sb_magic+1], ULTRASA_MAGIC1
    jne .nao
    cmp byte [ultrasa_sb_magic+2], ULTRASA_MAGIC2
    jne .nao
    cmp byte [ultrasa_sb_magic+3], ULTRASA_MAGIC3
    jne .nao
    cmp byte [ultrasa_sb_magic+4], ULTRASA_MAGIC4
    jne .nao
    cmp byte [ultrasa_sb_magic+5], ULTRASA_MAGIC5
    jne .nao
    cmp byte [ultrasa_sb_magic+6], ULTRASA_MAGIC6
    jne .nao
    cmp byte [ultrasa_sb_magic+7], ULTRASA_MAGIC7
    jne .nao
    clc
    ret
.nao:
    stc
    ret
; ------------------------------------------------------------
; Camada de abstração de dispositivo (blocos de 1024 bytes)
; Entrada: EAX = número do bloco
;          ultrasa_buffer_bloco = dados
; Saída: CF=0 ok
; ------------------------------------------------------------
ULTRASA_DISCO_LBA_BASE equ 1024  ; reserva área de boot (MBR/stage2/kernel/terminal)

ultrasa_ler_bloco:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    ; validação básica de bloco
    cmp eax, 0xFFFFFFFF
    je .erro

    cmp byte [ultrasa_dispositivo_atual], ULTRASA_DEV_RAM
    je .ram
    cmp byte [ultrasa_dispositivo_atual], ULTRASA_DEV_DISCO
    je .disco
.erro:
    stc
    jmp .fim

.ram:
    ; offset = bloco * 1024
    mov ebx, eax
    shl rbx, 10
    lea rsi, [ULTRASA_RAM_BASE + rbx]
    lea rdi, [ultrasa_buffer_bloco]
    mov rcx, ULTRASA_TAMANHO_BLOCO / 8
    rep movsq
    clc
    jmp .fim

.disco:
    ; 2 setores por bloco
    mov ebx, eax
    shl ebx, 1                  ; LBA setor
    add ebx, ULTRASA_DISCO_LBA_BASE
    mov eax, ebx
    lea rdi, [ultrasa_buffer_bloco]
    call storage_disco_ler_setor
    jc .fim
    add eax, 1
    lea rdi, [ultrasa_buffer_bloco + 512]
    call storage_disco_ler_setor
    jc .fim
    clc
    jmp .fim

.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

ultrasa_escrever_bloco:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    cmp eax, 0xFFFFFFFF
    je .erro

    cmp byte [ultrasa_dispositivo_atual], ULTRASA_DEV_RAM
    je .ram
    cmp byte [ultrasa_dispositivo_atual], ULTRASA_DEV_DISCO
    je .disco
.erro:
    stc
    jmp .fim

.ram:
    mov ebx, eax
    shl rbx, 10
    lea rdi, [ULTRASA_RAM_BASE + rbx]
    lea rsi, [ultrasa_buffer_bloco]
    mov rcx, ULTRASA_TAMANHO_BLOCO / 8
    rep movsq
    clc
    jmp .fim

.disco:
    mov ebx, eax
    shl ebx, 1
    add ebx, ULTRASA_DISCO_LBA_BASE
    mov eax, ebx
    lea rsi, [ultrasa_buffer_bloco]
    call storage_disco_escrever_setor
    jc .fim
    add eax, 1
    lea rsi, [ultrasa_buffer_bloco + 512]
    call storage_disco_escrever_setor
    jc .fim
    clc

.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret
; ------------------------------------------------------------
; ultrasa_montar
; Monta volume do dispositivo atual.
; Saída: CF=0 ok
; ------------------------------------------------------------
ultrasa_montar:
    push rax
    push rbx
    push rcx
    push rsi

    xor eax, eax
    call ultrasa_ler_bloco
    jc .erro
    call ultrasa_buffer_para_sb
    call ultrasa_validar_magic
    jc .erro
    cmp word [ultrasa_sb_versao], ULTRASA_VERSAO
    jne .erro
    cmp word [ultrasa_sb_tamanho_bloco], ULTRASA_TAMANHO_BLOCO
    jne .erro
    cmp dword [ultrasa_sb_total_blocos], 0
    je .erro
    mov byte [ultrasa_montado], 1
    clc
    jmp .fim
.erro:
    mov byte [ultrasa_montado], 0
    stc
.fim:
    pop rsi
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_salvar_superbloco
; ------------------------------------------------------------
ultrasa_salvar_superbloco:
    push rax
    call ultrasa_sb_para_buffer
    xor eax, eax
    call ultrasa_escrever_bloco
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_bitmap_obter
; Entrada: EAX = bloco
; Saída: CF=0 bit=0(livre), CF=1 bit=1(usado) ; também em AL
; ------------------------------------------------------------
ultrasa_bitmap_obter:
    push rbx
    push rcx
    push rdx
    push rsi

    mov ebx, eax
    shr eax, 3              ; byte index
    and ebx, 7              ; bit index
    mov ecx, eax            ; byte offset no bitmap

    mov eax, [ultrasa_sb_inicio_bitmap]
    call ultrasa_ler_bloco
    jc .erro

    lea rsi, [ultrasa_buffer_bloco]
    movzx eax, byte [rsi + rcx]
    mov ecx, ebx
    shr eax, cl
    and al, 1
    cmp al, 0
    je .livre
    stc
    jmp .fim
.livre:
    clc
    jmp .fim
.erro:
    stc
.fim:
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; ultrasa_bitmap_definir
; Entrada: EAX = bloco, BL = 0/1
; ------------------------------------------------------------
ultrasa_bitmap_definir:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9

    mov r8d, eax            ; bloco
    mov r9b, bl             ; valor
    mov ecx, eax
    shr ecx, 3              ; byte offset
    and eax, 7              ; bit index
    mov edx, eax

    mov eax, [ultrasa_sb_inicio_bitmap]
    call ultrasa_ler_bloco
    jc .fim

    lea rsi, [ultrasa_buffer_bloco]
    movzx eax, byte [rsi + rcx]
    mov bl, 1
    xchg cl, dl             ; cl = bit index, dl = byte offset
    shl bl, cl
    xchg cl, dl             ; cl = byte offset

    cmp r9b, 0
    je .limpar
    or al, bl
    jmp .gravar
.limpar:
    not bl
    and al, bl
.gravar:
    mov [rsi + rcx], al
    mov eax, [ultrasa_sb_inicio_bitmap]
    call ultrasa_escrever_bloco

.fim:
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_alocar_bloco
; Saída: EAX = bloco ou 0xFFFFFFFF se falha
; ------------------------------------------------------------
ultrasa_alocar_bloco:
    push rbx
    push rcx
    push rdx
    push rsi

    mov ecx, [ultrasa_sb_inicio_dados]
    mov edx, [ultrasa_sb_total_blocos]
.procura:
    cmp ecx, edx
    jae .cheio
    mov eax, ecx
    call ultrasa_bitmap_obter
    jc .usado
    ; livre -> alocar
    mov eax, ecx
    mov bl, 1
    call ultrasa_bitmap_definir
    dec dword [ultrasa_sb_blocos_livres]
    call ultrasa_salvar_superbloco
    mov eax, ecx
    jmp .fim
.usado:
    inc ecx
    jmp .procura
.cheio:
    mov eax, 0xFFFFFFFF
.fim:
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; ultrasa_liberar_bloco
; Entrada: EAX = bloco
; ------------------------------------------------------------
ultrasa_liberar_bloco:
    push rbx
    mov bl, 0
    call ultrasa_bitmap_definir
    inc dword [ultrasa_sb_blocos_livres]
    call ultrasa_salvar_superbloco
    pop rbx
    ret
; ------------------------------------------------------------
; ultrasa_normalizar_nome
; Entrada: RSI = nome origem, RDI = destino (32 bytes)
; Copia até 31 chars, maiúsculo, termina com 0
; ------------------------------------------------------------
ultrasa_normalizar_nome:
    push rax
    push rcx
    push rsi
    push rdi
    mov rcx, 31
.copia:
    mov al, [rsi]
    cmp al, 0
    je .preenche
    cmp al, '/'
    je .preenche
    cmp al, 'a'
    jb .ok
    cmp al, 'z'
    ja .ok
    sub al, 32
.ok:
    mov [rdi], al
    inc rsi
    inc rdi
    dec rcx
    jnz .copia
.preenche:
    mov byte [rdi], 0
    inc rdi
    dec rcx
    js .fim
    jz .fim
    ; preencher resto com 0 (não necessário, mas limpo)
.zera:
    mov byte [rdi], 0
    inc rdi
    dec rcx
    jnz .zera
.fim:
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_comparar_nome
; Entrada: RSI = nome1 (normalizado, 32), RDI = nome2 (normalizado, 32)
; Saída: ZF=1 se iguais
; ------------------------------------------------------------
ultrasa_comparar_nome:
    push rax
    push rcx
    push rsi
    push rdi
    mov rcx, 32
.loop:
    mov al, [rsi]
    cmp al, [rdi]
    jne .diff
    cmp al, 0
    je .igual
    inc rsi
    inc rdi
    dec rcx
    jnz .loop
.igual:
    xor eax, eax      ; ZF=1
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret
.diff:
    mov al, 1
    cmp al, 0          ; ZF=0
    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_dir_encontrar
; Procura nome no diretório raiz (ou em dir especificado)
; Entrada: RSI = ponteiro para nome (string)
;          EDX = bloco inicial do diretório (0 = raiz)
; Saída: CF=0 => EAX = índice da entrada, EBX = bloco do dir, RDI aponta para entrada no buffer
;        CF=1 não encontrado
; Guarda também: [ultrasa_encontrado_dir_bloco], [ultrasa_encontrado_indice], [ultrasa_encontrado_offset]
; ------------------------------------------------------------
ultrasa_encontrado_dir_bloco: dd 0
ultrasa_encontrado_indice:    dd 0
ultrasa_encontrado_offset:    dd 0

ultrasa_dir_encontrar:
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11

    ; normalizar nome procurado
    push rdi
    push rsi
    lea rdi, [ultrasa_nome_tmp]
    call ultrasa_normalizar_nome
    pop rsi
    pop rdi


    ; determinar bloco inicial e contagem
    cmp edx, 0
    jne .dir_custom
    mov r8d, [ultrasa_sb_inicio_raiz]
    mov r9d, [ultrasa_sb_blocos_raiz]


    jmp .scan
.dir_custom:
    mov r8d, edx
    mov r9d, 1              ; dir simples = 1 bloco

.scan:
    xor r10d, r10d          ; índice global
.bloco_loop:
    cmp r9d, 0
    je .nao
    mov eax, r8d
    call ultrasa_ler_bloco
    jc .nao

    xor r11d, r11d          ; offset dentro do bloco
.entrada_loop:
    cmp r11d, ULTRASA_TAMANHO_BLOCO
    jae .prox_bloco
    lea rdi, [ultrasa_buffer_bloco]
    add rdi, r11
    mov al, [rdi]           ; primeiro byte do nome
    cmp al, 0
    je .vazio
    ; comparar
    push rsi
    push rdi
    lea rsi, [ultrasa_nome_tmp]
    ; rdi já aponta para nome da entrada
    call ultrasa_comparar_nome
    pop rdi
    pop rsi
    jne .vazio
    ; achou
    mov eax, r10d
    mov ebx, r8d
    mov [ultrasa_encontrado_dir_bloco], r8d
    mov [ultrasa_encontrado_indice], r10d
    mov [ultrasa_encontrado_offset], r11d
    clc
    jmp .fim
.vazio:
    add r11d, ULTRASA_TAM_ENTRADA
    inc r10d
    jmp .entrada_loop

.prox_bloco:
    inc r8d
    dec r9d
    jmp .bloco_loop

.nao:
    stc
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    ret
; ------------------------------------------------------------
; ultrasa_dir_encontrar_livre
; Entrada: EDX = bloco inicial do diretório (0=raiz)
; Saída: CF=0 => EBX=bloco, ECX=offset, EAX=indice
; ------------------------------------------------------------
ultrasa_dir_encontrar_livre:
    push rdx
    push rsi
    push r8
    push r9
    push r10
    push r11

    cmp edx, 0
    jne .dir_custom
    mov r8d, [ultrasa_sb_inicio_raiz]
    mov r9d, [ultrasa_sb_blocos_raiz]
    jmp .scan
.dir_custom:
    mov r8d, edx
    mov r9d, 1

.scan:
    xor r10d, r10d
.bloco_loop:
    cmp r9d, 0
    je .nao
    mov eax, r8d
    call ultrasa_ler_bloco
    jc .nao
    xor r11d, r11d
.entrada_loop:
    cmp r11d, ULTRASA_TAMANHO_BLOCO
    jae .prox_bloco
    lea rsi, [ultrasa_buffer_bloco]
    add rsi, r11
    cmp byte [rsi], 0
    jne .ocupada
    cmp byte [rsi + 32], ULTRASA_TIPO_LIVRE
    jne .ocupada_nome_zero_mas_tipo
    ; livre
    mov eax, r10d
    mov ebx, r8d
    mov ecx, r11d
    clc
    jmp .fim
.ocupada_nome_zero_mas_tipo:
    ; se nome vazio e tipo livre, considerar livre
.ocupada:
    add r11d, ULTRASA_TAM_ENTRADA
    inc r10d
    jmp .entrada_loop
.prox_bloco:
    inc r8d
    dec r9d
    jmp .bloco_loop
.nao:
    stc
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    ret

; ------------------------------------------------------------
; ultrasa_criar_entrada
; Entrada: RSI = nome, DL = tipo (1 arquivo, 2 dir)
; Saída: CF=0 ok
; ------------------------------------------------------------
ultrasa_criar_entrada:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    mov r8b, dl             ; tipo
    mov r9, rsi             ; nome

    ; já existe?
    xor edx, edx
    mov rsi, r9
    call ultrasa_dir_encontrar
    jnc .ja_existe

    ; achar slot livre
    xor edx, edx
    call ultrasa_dir_encontrar_livre
    jc .erro

    mov r10d, ebx           ; bloco do diretorio
    mov r11d, ecx           ; offset

    ; se for diretório, alocar bloco da tabela antes
    xor r12d, r12d          ; start block = 0
    cmp r8b, ULTRASA_TIPO_DIRETORIO
    jne .montar_entrada
    call ultrasa_alocar_bloco
    cmp eax, 0xFFFFFFFF
    je .erro
    mov r12d, eax
    ; zerar bloco do novo diretório
    call ultrasa_zerar_buffer
    mov eax, r12d
    call ultrasa_escrever_bloco

.montar_entrada:
    ; reler bloco do diretório pai
    mov eax, r10d
    call ultrasa_ler_bloco
    jc .erro

    lea rdi, [ultrasa_buffer_bloco]
    add rdi, r11
    ; zerar entrada
    push rdi
    mov rcx, ULTRASA_TAM_ENTRADA
    xor al, al
.zerar:
    mov [rdi], al
    inc rdi
    dec rcx
    jnz .zerar
    pop rdi

    ; nome
    push rdi
    mov rsi, r9
    call ultrasa_normalizar_nome
    pop rdi

    mov byte [rdi + 32], r8b
    mov byte [rdi + 33], 0
    mov dword [rdi + 36], r12d
    mov dword [rdi + 40], 0

    mov eax, r10d
    call ultrasa_escrever_bloco
    clc
    jmp .fim

.ja_existe:
    clc
    jmp .fim
.erro:
    stc
.fim:
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
; ------------------------------------------------------------
; ultrasa_alocar_blocos_contiguos
; Entrada: ECX = quantidade de blocos
; Saída: EAX = bloco inicial ou 0xFFFFFFFF
; ------------------------------------------------------------
ultrasa_alocar_blocos_contiguos:
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9
    push r10

    mov r8d, ecx            ; quantidade necessária
    cmp r8d, 0
    jne .ok_qtd
    mov eax, 0
    jmp .fim
.ok_qtd:
    mov r9d, [ultrasa_sb_inicio_dados]
    mov r10d, [ultrasa_sb_total_blocos]

.busca_inicio:
    cmp r9d, r10d
    jae .cheio
    ; testar sequência a partir de r9d
    xor ecx, ecx
    mov edx, r9d
.testa_seq:
    cmp ecx, r8d
    je .achou
    cmp edx, r10d
    jae .cheio
    mov eax, edx
    call ultrasa_bitmap_obter
    jc .falhou_seq        ; usado
    inc ecx
    inc edx
    jmp .testa_seq
.falhou_seq:
    inc r9d
    jmp .busca_inicio

.achou:
    ; marcar blocos como usados
    xor ecx, ecx
    mov edx, r9d
.marca:
    cmp ecx, r8d
    je .marcado
    mov eax, edx
    mov bl, 1
    call ultrasa_bitmap_definir
    inc ecx
    inc edx
    jmp .marca
.marcado:
    sub [ultrasa_sb_blocos_livres], r8d
    call ultrasa_salvar_superbloco
    mov eax, r9d
    jmp .fim

.cheio:
    mov eax, 0xFFFFFFFF
.fim:
    pop r10
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; ultrasa_liberar_blocos
; Entrada: EAX = inicio, ECX = quantidade
; ------------------------------------------------------------
ultrasa_liberar_blocos:
    push rax
    push rbx
    push rcx
    push rdx
    push r8
    push r9
    mov r8d, eax            ; inicio
    mov r9d, ecx            ; quantidade
.loop:
    cmp r9d, 0
    je .fim
    mov eax, r8d
    mov bl, 0
    call ultrasa_bitmap_definir
    inc dword [ultrasa_sb_blocos_livres]
    inc r8d
    dec r9d
    jmp .loop
.fim:
    call ultrasa_salvar_superbloco
    pop r9
    pop r8
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
; ------------------------------------------------------------
; ultrasa_escrever_arquivo
; Entrada: RSI = nome, RDI = dados, RCX = tamanho
; Saída: CF=0 ok
; ------------------------------------------------------------
ultrasa_escrever_arquivo:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13

    mov r8, rsi             ; nome
    mov r9, rdi             ; dados
    mov r10d, ecx           ; tamanho


    ; calcular blocos necessários
    mov eax, r10d
    add eax, ULTRASA_TAMANHO_BLOCO - 1
    shr eax, 10             ; /1024
    cmp eax, 0
    jne .tem_blocos
    mov eax, 1
.tem_blocos:
    mov r11d, eax           ; blocos necessarios

    ; procurar entrada existente
    xor edx, edx
    mov rsi, r8
    call ultrasa_dir_encontrar
    jc .criar_nova


    ; existe: liberar blocos antigos
    mov r12d, [rdi + 36]    ; start antigo
    mov r13d, [rdi + 40]    ; tamanho antigo
    mov eax, r13d
    add eax, ULTRASA_TAMANHO_BLOCO - 1
    shr eax, 10
    mov ecx, eax            ; blocos antigos
    cmp r12d, 0
    je .sem_liberar
    cmp ecx, 0
    je .sem_liberar
    mov eax, r12d
    call ultrasa_liberar_blocos
.sem_liberar:
    jmp .alocar

.criar_nova:
    ; criar entrada de arquivo
    mov rsi, r8
    mov dl, ULTRASA_TIPO_ARQUIVO
    call ultrasa_criar_entrada
    jc .erro

.alocar:
    ; alocar blocos novos
    mov ecx, r11d
    call ultrasa_alocar_blocos_contiguos
    cmp eax, 0xFFFFFFFF
    je .erro
    mov r12d, eax           ; novo start


    ; escrever dados nos blocos
    xor ecx, ecx            ; bloco atual
    mov r13, r9             ; ponteiro dados
.escreve_loop:
    cmp ecx, r11d
    jae .atualiza_entrada
    call ultrasa_zerar_buffer
    ; copiar até 1024 bytes
    push rcx
    mov ecx, ULTRASA_TAMANHO_BLOCO
    ; quanto resta?
    mov eax, r10d
    ; bytes já copiados = (loop index) * 1024
    ; mas não temos index fácil; usar r13 offset
    ; calcular restante
    pop rcx
    push rcx
    mov eax, ecx
    shl eax, 10
    ; restante = tamanho - eax
    mov edx, r10d
    sub edx, eax
    cmp edx, ULTRASA_TAMANHO_BLOCO
    jbe .tam_ok
    mov edx, ULTRASA_TAMANHO_BLOCO
.tam_ok:
    ; copiar edx bytes de r13 para buffer
    push rsi
    push rdi
    push rcx
    mov rcx, rdx
    mov rsi, r13
    lea rdi, [ultrasa_buffer_bloco]
    rep movsb
    pop rcx
    pop rdi
    pop rsi
    add r13, ULTRASA_TAMANHO_BLOCO
    ; escrever bloco
    mov eax, r12d
    add eax, ecx
    call ultrasa_escrever_bloco
    jc .erro_pop
    pop rcx
    inc ecx
    jmp .escreve_loop

.erro_pop:
    pop rcx
    jmp .erro

.atualiza_entrada:
    ; atualizar entrada com start e tamanho
    xor edx, edx
    mov rsi, r8
    call ultrasa_dir_encontrar
    jc .erro
    ; rdi aponta para entrada no buffer, ebx=dir bloco
    mov [rdi + 36], r12d
    mov [rdi + 40], r10d
    mov byte [rdi + 32], ULTRASA_TIPO_ARQUIVO
    mov eax, [ultrasa_encontrado_dir_bloco]
    call ultrasa_escrever_bloco
    clc
    jmp .fim

.erro:
    stc
.fim:
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
; ------------------------------------------------------------
; ultrasa_ler_arquivo
; Entrada: RSI = nome, RDI = destino, RCX = max bytes
; Saída: RAX = bytes lidos (0xFFFFFFFF erro)
; ------------------------------------------------------------
ultrasa_ler_arquivo:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    push r12

    mov r8, rdi             ; destino
    mov r9d, ecx            ; max
    xor edx, edx
    call ultrasa_dir_encontrar
    jc .erro

    mov r10d, [rdi + 36]    ; start
    mov r11d, [rdi + 40]    ; tamanho
    cmp r11d, r9d
    jbe .tam_ok
    mov r11d, r9d
.tam_ok:
    ; ler blocos
    xor r12d, r12d          ; bytes copiados
    mov ebx, r10d           ; bloco atual
.ler_loop:
    cmp r12d, r11d
    jae .ok
    mov eax, ebx
    call ultrasa_ler_bloco
    jc .erro
    ; copiar do buffer
    mov ecx, ULTRASA_TAMANHO_BLOCO
    mov eax, r11d
    sub eax, r12d
    cmp ecx, eax
    jbe .copia
    mov ecx, eax
.copia:
    push rsi
    push rdi
    lea rsi, [ultrasa_buffer_bloco]
    mov rdi, r8
    add rdi, r12
    rep movsb
    pop rdi
    pop rsi
    add r12d, ULTRASA_TAMANHO_BLOCO
    inc ebx
    jmp .ler_loop

.ok:
    mov eax, r11d
    jmp .fim
.erro:
    mov rax, 0xFFFFFFFFFFFFFFFF
.fim:
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; ultrasa_remover
; Entrada: RSI = nome
; Saída: CF=0 ok
; ------------------------------------------------------------
ultrasa_remover:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push r8
    push r9

    xor edx, edx
    call ultrasa_dir_encontrar
    jc .erro

    mov r8d, [rdi + 36]
    mov r9d, [rdi + 40]
    mov eax, r9d
    add eax, ULTRASA_TAMANHO_BLOCO - 1
    shr eax, 10
    mov ecx, eax
    cmp r8d, 0
    je .limpa
    cmp ecx, 0
    je .limpa
    mov eax, r8d
    call ultrasa_liberar_blocos

.limpa:
    ; reler entrada e zerar
    xor edx, edx
    ; RSI ainda tem nome? não garantido; mas chamador passou. 
    ; vamos apenas zerar no buffer atual? buffer foi clobberado por bitmap.
    ; então refazer busca
    ; (nome original perdido) - isso é um bug de API. Contornar: pedir nome de novo não dá.
    ; solução: salvar nome antes. Mas simplificar: não suportar remover após liberar nesta versão.
    ; Melhor: refazer com nome salvo em ultrasa_nome_tmp (encontrar já normalizou).
    lea rsi, [ultrasa_nome_tmp]
    xor edx, edx
    call ultrasa_dir_encontrar
    jc .erro
    ; zerar entrada
    mov rcx, ULTRASA_TAM_ENTRADA
    xor al, al
.z:
    mov [rdi], al
    inc rdi
    dec rcx
    jnz .z
    mov eax, [ultrasa_encontrado_dir_bloco]
    call ultrasa_escrever_bloco
    clc
    jmp .fim

.erro:
    stc
.fim:
    pop r9
    pop r8
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
; ------------------------------------------------------------
; ultrasa_u32_para_decimal
; Entrada: EAX = valor, RDI = destino
; Saída: RCX = chars escritos
; ------------------------------------------------------------
ultrasa_u32_para_decimal:
    push rax
    push rbx
    push rdx
    push rsi
    push r8
    push r9
    mov r8, rdi
    mov ebx, 10
    xor r9d, r9d
    cmp eax, 0
    jne .conv
    mov byte [rdi], '0'
    mov rcx, 1
    jmp .fim
.conv:
.pushd:
    cmp eax, 0
    je .popd
    xor edx, edx
    div ebx
    push rdx
    inc r9d
    jmp .pushd
.popd:
    mov ecx, r9d
    mov rdi, r8
.out:
    cmp r9d, 0
    je .fim
    pop rax
    add al, '0'
    mov [rdi], al
    inc rdi
    dec r9d
    jmp .out
.fim:
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rbx
    pop rax
    ret
; ------------------------------------------------------------
; ultrasa_listar
; Entrada: RDI = buffer destino, RCX = tamanho max
; Saída: RAX = bytes escritos
; ------------------------------------------------------------
ultrasa_listar:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13

    mov r8, rdi             ; destino
    mov r9d, ecx            ; max
    xor r10d, r10d          ; escrito
    mov r11d, [ultrasa_sb_inicio_raiz]
    mov r12d, [ultrasa_sb_blocos_raiz]

.bloco_loop:
    cmp r12d, 0
    je .fim
    mov eax, r11d
    call ultrasa_ler_bloco
    jc .fim
    xor r13d, r13d
.ent:
    cmp r13d, ULTRASA_TAMANHO_BLOCO
    jae .prox_bloco
    lea rsi, [ultrasa_buffer_bloco]
    add rsi, r13
    cmp byte [rsi], 0
    je .next_ent
    cmp byte [rsi+32], ULTRASA_TIPO_LIVRE
    je .next_ent

    ; copiar nome
    push rsi
    mov rcx, 32
.copia_nome:
    mov al, [rsi]
    cmp al, 0
    je .nome_fim
    ; verificar espaço
    mov eax, r10d
    inc eax
    cmp eax, r9d
    jae .nome_trunc
    mov al, [rsi]
    mov [r8 + r10], al
    inc r10d
    inc rsi
    dec rcx
    jnz .copia_nome
    jmp .nome_fim
.nome_trunc:
    pop rsi
    jmp .fim
.nome_fim:
    pop rsi

    ; separador
    mov eax, r10d
    add eax, 8
    cmp eax, r9d
    jae .fim
    mov byte [r8 + r10], ' '
    inc r10d
    mov byte [r8 + r10], ' '
    inc r10d

    ; tipo
    cmp byte [rsi+32], ULTRASA_TIPO_DIRETORIO
    je .dir
    mov byte [r8+r10], '<'
    mov byte [r8+r10+1], 'A'
    mov byte [r8+r10+2], 'R'
    mov byte [r8+r10+3], 'Q'
    mov byte [r8+r10+4], '>'
    add r10d, 5
    jmp .tam
.dir:
    mov byte [r8+r10], '<'
    mov byte [r8+r10+1], 'D'
    mov byte [r8+r10+2], 'I'
    mov byte [r8+r10+3], 'R'
    mov byte [r8+r10+4], '>'
    add r10d, 5
.tam:
    mov byte [r8+r10], ' '
    inc r10d
    ; tamanho decimal
    push rsi
    push rdi
    mov eax, [rsi+40]
    lea rdi, [r8 + r10]
    call ultrasa_u32_para_decimal
    add r10d, ecx
    pop rdi
    pop rsi

    ; newline
    mov byte [r8+r10], 10
    inc r10d

.next_ent:
    add r13d, ULTRASA_TAM_ENTRADA
    jmp .ent

.prox_bloco:
    inc r11d
    dec r12d
    jmp .bloco_loop

.fim:
    mov eax, r10d
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret
; ------------------------------------------------------------
; ultrasa_info
; Entrada: RDI = buffer destino, RCX = max
; Saída: RAX = bytes escritos
; ------------------------------------------------------------
ultrasa_info:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9

    mov r8, rdi
    xor r9d, r9d
    mov edx, ecx

    ; "UltraSA v1\n"
    lea rsi, [ultrasa_txt_info1]
    call ultrasa_copiar_cstr
    ; volume
    lea rsi, [ultrasa_txt_volume]
    call ultrasa_copiar_cstr
    lea rsi, [ultrasa_sb_nome_volume]
    call ultrasa_copiar_cstr_32
    mov byte [r8+r9], 10
    inc r9d
    ; backend
    lea rsi, [ultrasa_txt_backend]
    call ultrasa_copiar_cstr
    cmp byte [ultrasa_dispositivo_atual], ULTRASA_DEV_RAM
    jne .b2
    lea rsi, [ultrasa_txt_ram]
    call ultrasa_copiar_cstr
    jmp .bfin
.b2:
    cmp byte [ultrasa_dispositivo_atual], ULTRASA_DEV_DISCO
    jne .b3
    lea rsi, [ultrasa_txt_disco]
    call ultrasa_copiar_cstr
    jmp .bfin
.b3:
    lea rsi, [ultrasa_txt_iso]
    call ultrasa_copiar_cstr
.bfin:
    mov byte [r8+r9], 10
    inc r9d
    ; blocos totais
    lea rsi, [ultrasa_txt_blocos]
    call ultrasa_copiar_cstr
    mov eax, [ultrasa_sb_total_blocos]
    lea rdi, [r8+r9]
    call ultrasa_u32_para_decimal
    add r9d, ecx
    mov byte [r8+r9], 10
    inc r9d
    ; livres
    lea rsi, [ultrasa_txt_livres]
    call ultrasa_copiar_cstr
    mov eax, [ultrasa_sb_blocos_livres]
    lea rdi, [r8+r9]
    call ultrasa_u32_para_decimal
    add r9d, ecx
    mov byte [r8+r9], 10
    inc r9d
    ; iso
    lea rsi, [ultrasa_txt_iso_status]
    call ultrasa_copiar_cstr
    cmp byte [ultrasa_iso_montado], 1
    jne .iso_nao
    lea rsi, [ultrasa_txt_sim]
    call ultrasa_copiar_cstr
    jmp .iso_f
.iso_nao:
    lea rsi, [ultrasa_txt_nao]
    call ultrasa_copiar_cstr
.iso_f:
    mov byte [r8+r9], 10
    inc r9d

    mov eax, r9d
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

; copia C string (0-terminated) para r8+r9, respeita rdx max
ultrasa_copiar_cstr:
    push rax
.loop:
    mov al, [rsi]
    cmp al, 0
    je .fim
    cmp r9d, edx
    jae .fim
    mov [r8+r9], al
    inc r9d
    inc rsi
    jmp .loop
.fim:
    pop rax
    ret

ultrasa_copiar_cstr_32:
    push rax
    push rcx
    mov ecx, 32
.loop:
    mov al, [rsi]
    cmp al, 0
    je .fim
    cmp ecx, 0
    je .fim
    cmp r9d, edx
    jae .fim
    mov [r8+r9], al
    inc r9d
    inc rsi
    dec ecx
    jmp .loop
.fim:
    pop rcx
    pop rax
    ret

ultrasa_txt_info1:      db 'UltraSA v1 (Ultra Sistema de Arquivos)', 0
ultrasa_txt_volume:     db 'Volume: ', 0
ultrasa_txt_backend:    db 'Backend: ', 0
ultrasa_txt_ram:        db 'RAM (volatil)', 0
ultrasa_txt_disco:      db 'DISCO (persistente)', 0
ultrasa_txt_iso:        db 'ISO9660 (leitura)', 0
ultrasa_txt_blocos:     db 'Blocos totais: ', 0
ultrasa_txt_livres:     db 'Blocos livres: ', 0
ultrasa_txt_iso_status: db 'ISO9660 detectado: ', 0
ultrasa_txt_sim:        db 'sim', 0
ultrasa_txt_nao:        db 'nao', 0
; ------------------------------------------------------------
; ISO9660 compat (leitura)
; ------------------------------------------------------------
ultrasa_iso_buffer: times 2048 db 0

ultrasa_iso_preparar:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    mov byte [ultrasa_iso_montado], 0

    ; ATAPI já deve estar inicializado pelo disco_inicializar; tenta garantir
    call disco_inicializar
    jc .fim

    ; ler PVD (LBA 16)
    mov eax, 16
    lea rdi, [ultrasa_iso_buffer]
    call atapi_ler_setor_2048
    jc .fim

    ; validar 'CD001'
    lea rsi, [ultrasa_iso_buffer]
    cmp byte [rsi + 1], 'C'
    jne .fim
    cmp byte [rsi + 2], 'D'
    jne .fim
    cmp byte [rsi + 3], '0'
    jne .fim
    cmp byte [rsi + 4], '0'
    jne .fim
    cmp byte [rsi + 5], '1'
    jne .fim

    ; root directory record em offset 156
    mov eax, [rsi + 156 + 2]    ; LBA extent
    mov ebx, [rsi + 156 + 10]   ; tamanho
    mov [ultrasa_iso_lba_raiz], eax
    mov [ultrasa_iso_tamanho_raiz], ebx
    mov byte [ultrasa_iso_montado], 1

    mov rsi, msg_ultrasa_iso_ok
    call video_escrever_texto

.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_iso_listar
; Entrada: RDI = buffer destino, RCX = max
; Saída: RAX = bytes escritos
; ------------------------------------------------------------
ultrasa_iso_listar:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    push r12

    mov r8, rdi
    mov r9d, ecx
    xor r10d, r10d

    cmp byte [ultrasa_iso_montado], 1
    jne .fim

    ; ler diretório raiz (primeiros setores, até 4KB)
    ; usar buffer temporário em 0x00500000? pode não estar mapeado.
    ; usar ultrasa_iso_buffer para um setor por vez e listar nomes.
    mov r11d, [ultrasa_iso_lba_raiz]
    mov r12d, [ultrasa_iso_tamanho_raiz]
    add r12d, 2047
    shr r12d, 11            ; setores

.setor_loop:
    cmp r12d, 0
    je .fim
    mov eax, r11d
    lea rdi, [ultrasa_iso_buffer]
    call atapi_ler_setor_2048
    jc .fim

    ; percorrer registros neste setor
    xor ebx, ebx
.reg:
    cmp ebx, 2048
    jae .prox_setor
    lea rsi, [ultrasa_iso_buffer + rbx]
    movzx edx, byte [rsi]   ; tamanho registro
    cmp dl, 0
    je .prox_setor
    movzx ecx, byte [rsi + 32] ; nome len
    cmp cl, 1
    jbe .pular_reg          ; \0 ou \1 = . e ..

    ; copiar nome
    push rsi
    push rcx
    lea rsi, [rsi + 33]
.nome:
    cmp ecx, 0
    je .nome_ok
    mov al, [rsi]
    cmp al, ';'
    je .nome_ok
    cmp r10d, r9d
    jae .nome_ok
    mov [r8 + r10], al
    inc r10d
    inc rsi
    dec ecx
    jmp .nome
.nome_ok:
    mov byte [r8+r10], 10
    inc r10d
    pop rcx
    pop rsi

.pular_reg:
    movzx edx, byte [rsi]
    add ebx, edx
    jmp .reg

.prox_setor:
    inc r11d
    dec r12d
    jmp .setor_loop

.fim:
    mov eax, r10d
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret
; ------------------------------------------------------------
; ultrasa_iso_ler_arquivo
; Entrada: RSI = nome (ASCII, suporta "PASTA/ARQ" 1 nível), RDI = destino, RCX = max
; Saída: RAX = tamanho ou -1
; ------------------------------------------------------------
ultrasa_iso_ler_arquivo:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14

    mov r8, rsi             ; nome
    mov r9, rdi             ; destino
    mov r10d, ecx           ; max

    cmp byte [ultrasa_iso_montado], 1
    jne .erro

    ; separar caminho (DIR/NOME ou NOME)
    lea rdi, [ultrasa_iso_nome_dir]
    xor ecx, ecx
    mov byte [rdi], 0
    lea rdi, [ultrasa_iso_nome_arq]
    mov rsi, r8
.copia_nome:
    mov al, [rsi]
    cmp al, 0
    je .sem_barra
    cmp al, '/'
    je .tem_barra
    mov [rdi], al
    inc rdi
    inc rsi
    jmp .copia_nome
.tem_barra:
    mov byte [rdi], 0
    ; copiar parte dir para ultrasa_iso_nome_dir
    push rsi
    lea rsi, [ultrasa_iso_nome_arq]
    lea rdi, [ultrasa_iso_nome_dir]
.cpdir:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    cmp al, 0
    jne .cpdir
    pop rsi
    inc rsi                 ; pula '/'
    ; copiar resto como nome do arquivo
    lea rdi, [ultrasa_iso_nome_arq]
.cparq:
    mov al, [rsi]
    mov [rdi], al
    inc rsi
    inc rdi
    cmp al, 0
    jne .cparq
    jmp .nome_pronto
.sem_barra:
    mov byte [rdi], 0
    mov byte [ultrasa_iso_nome_dir], 0

.nome_pronto:
    ; determinar diretório base (raiz ou subdir)
    mov r13d, [ultrasa_iso_lba_raiz]
    mov r14d, [ultrasa_iso_tamanho_raiz]

    cmp byte [ultrasa_iso_nome_dir], 0
    je .dir_pronto

    ; procurar subdiretório na raiz
    ; construir alvo = DIR (sem ;1 para diretório, mas ISO usa nome sem extensão; tentamos como está)
    lea rbx, [ultrasa_iso_nome_dir]
    mov [nome_alvo_ptr], rbx
    ; calcular tamanho
    xor rcx, rcx
.len_dir:
    cmp byte [rbx + rcx], 0
    je .len_dir_ok
    inc rcx
    jmp .len_dir
.len_dir_ok:
    mov [nome_alvo_tamanho], rcx

    ; ler raiz no buffer
    mov eax, r13d
    mov ecx, r14d
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 2
    jbe .setores_ok_r
    mov ecx, 2
.setores_ok_r:
    mov r11d, ecx
    mov r12d, eax
    lea rdi, [ultrasa_iso_dirbuffer]
.ler_raiz:
    cmp r11d, 0
    je .busca_dir
    mov eax, r12d
    call atapi_ler_setor_2048
    jc .erro
    add rdi, 2048
    inc r12d
    dec r11d
    jmp .ler_raiz
.busca_dir:
    lea rsi, [ultrasa_iso_dirbuffer]
    mov ecx, r14d
    call iso_procurar_entrada
    jc .erro
    mov r13d, eax
    mov r14d, ebx

.dir_pronto:
    ; construir nome arquivo com ;1
    lea rdi, [ultrasa_nome_tmp]
    lea rsi, [ultrasa_iso_nome_arq]
.copia_arq:
    mov al, [rsi]
    cmp al, 0
    je .suf
    mov [rdi], al
    inc rsi
    inc rdi
    jmp .copia_arq
.suf:
    ; se nome não contém '.', usar '.;1' (ISO9660 sem extensão)
    push rdi
    lea rbx, [ultrasa_nome_tmp]
    xor rcx, rcx
.tem_ponto:
    cmp rbx, rdi
    jae .sem_ponto
    cmp byte [rbx], '.'
    je .com_ponto
    inc rbx
    jmp .tem_ponto
.com_ponto:
    pop rdi
    mov byte [rdi], ';'
    mov byte [rdi+1], '1'
    mov byte [rdi+2], 0
    jmp .nome_ok2
.sem_ponto:
    pop rdi
    mov byte [rdi], '.'
    mov byte [rdi+1], ';'
    mov byte [rdi+2], '1'
    mov byte [rdi+3], 0
.nome_ok2:
    lea rbx, [ultrasa_nome_tmp]
    mov [nome_alvo_ptr], rbx
    xor rcx, rcx
.len_a:
    cmp byte [rbx + rcx], 0
    je .len_a_ok
    inc rcx
    jmp .len_a
.len_a_ok:
    mov [nome_alvo_tamanho], rcx

    ; ler dir alvo
    mov eax, r13d
    mov ecx, r14d
    add ecx, 2047
    shr ecx, 11
    cmp ecx, 2
    jbe .setores_ok
    mov ecx, 2
.setores_ok:
    mov r11d, ecx
    mov r12d, r13d
    lea rdi, [ultrasa_iso_dirbuffer]
.ler_dir:
    cmp r11d, 0
    je .buscar
    mov eax, r12d
    call atapi_ler_setor_2048
    jc .erro
    add rdi, 2048
    inc r12d
    dec r11d
    jmp .ler_dir

.buscar:
    lea rsi, [ultrasa_iso_dirbuffer]
    mov ecx, r14d
    call iso_procurar_entrada
    jc .erro

    cmp ebx, r10d
    jbe .ok_tam
    mov ebx, r10d
.ok_tam:
    mov r10d, ebx
    mov rdi, r9
    call iso_carregar_arquivo
    mov eax, r10d
    jmp .fim

.erro:
    mov rax, 0xFFFFFFFFFFFFFFFF
.fim:
    pop r14
    pop r13
    pop r12
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret

ultrasa_iso_dirbuffer: times 4096 db 0
ultrasa_iso_nome_dir: times 64 db 0
ultrasa_iso_nome_arq: times 64 db 0

; ------------------------------------------------------------
; Camada de abstração de storage em disco (setor 512 bytes)
; Seleciona backend real disponível (ATA PIO por enquanto).
; ------------------------------------------------------------
storage_disco_inicializar:
    push rax
    ; Tentar ATA PIO (implementado e funcional)
    call ata_inicializar
    cmp byte [ata_presente], 1
    jne .tenta_ahci
    mov byte [storage_backend_disco], STORAGE_BACKEND_ATA_PIO
    mov byte [hw_drv_ata_pio], 1
    pop rax
    ret
.tenta_ahci:
    ; Fallback: AHCI mínimo (somente se inicialização completa funcionar)
    call ahci_inicializar
    jc .nenhum
    cmp byte [ahci_presente], 1
    jne .nenhum
    mov byte [storage_backend_disco], STORAGE_BACKEND_AHCI
    mov byte [hw_drv_ahci], 1
    mov byte [ata_presente], 1      ; compat: indica disco disponível
    pop rax
    ret
.nenhum:
    mov byte [storage_backend_disco], STORAGE_BACKEND_NENHUM
    pop rax
    ret

storage_disco_ler_setor:
    ; EAX=LBA, RDI=buffer
    cmp byte [storage_backend_disco], STORAGE_BACKEND_ATA_PIO
    je .ata
    cmp byte [storage_backend_disco], STORAGE_BACKEND_AHCI
    je .ahci
    stc
    ret
.ata:
    jmp ata_ler_setor
.ahci:
    jmp ahci_ler_setor

storage_disco_escrever_setor:
    ; EAX=LBA, RSI=buffer
    cmp byte [storage_backend_disco], STORAGE_BACKEND_ATA_PIO
    je .ata
    cmp byte [storage_backend_disco], STORAGE_BACKEND_AHCI
    je .ahci
    stc
    ret
.ata:
    jmp ata_escrever_setor
.ahci:
    jmp ahci_escrever_setor

; ------------------------------------------------------------
; ATA PIO (disco persistente) - LBA28, 1 setor 512 bytes
; ------------------------------------------------------------
ata_inicializar:
    push rax
    push rbx
    push rcx
    push rdx

    cmp byte [ata_ja_inicializado], 1
    je .fim_ok

    mov byte [ata_presente], 0

    ; Não tocar no drive ATAPI detectado
    ; Tentar primary master
    cmp word [atapi_base], ATA_PRIMARIO_BASE
    jne .pm_tentar
    cmp byte [atapi_drive], 0xA0
    je .pm_slave
.pm_tentar:
    mov dx, ATA_PRIMARIO_BASE + 6
    mov al, 0xA0
    out dx, al
    call ata_delay
    mov dx, ATA_PRIMARIO_BASE + 7
    in al, dx
    cmp al, 0xFF
    je .pm_slave
    cmp al, 0x00
    je .pm_slave
    ; evitar se for ATAPI (assinatura)
    mov dx, ATA_PRIMARIO_BASE + 4
    in al, dx
    mov bl, al
    mov dx, ATA_PRIMARIO_BASE + 5
    in al, dx
    cmp bl, 0x14
    je .pm_slave
    cmp bl, 0x69
    je .pm_slave
    mov byte [ata_drive], 0xE0
    mov byte [ata_presente], 1
    mov byte [ata_ja_inicializado], 1
    mov byte [hw_drv_ata_pio], 1
    jmp .fim_ok

.pm_slave:
    cmp word [atapi_base], ATA_PRIMARIO_BASE
    jne .ps_tentar
    cmp byte [atapi_drive], 0xB0
    je .nenhum
.ps_tentar:
    mov dx, ATA_PRIMARIO_BASE + 6
    mov al, 0xB0
    out dx, al
    call ata_delay
    mov dx, ATA_PRIMARIO_BASE + 7
    in al, dx
    cmp al, 0xFF
    je .nenhum
    cmp al, 0x00
    je .nenhum
    mov dx, ATA_PRIMARIO_BASE + 4
    in al, dx
    mov bl, al
    cmp bl, 0x14
    je .nenhum
    cmp bl, 0x69
    je .nenhum
    mov byte [ata_drive], 0xF0
    mov byte [ata_presente], 1
    mov byte [ata_ja_inicializado], 1
    mov byte [hw_drv_ata_pio], 1
    jmp .fim_ok

.nenhum:
    mov byte [ata_presente], 0
    mov byte [ata_ja_inicializado], 1
    jmp .fim

.fim_ok:
.fim:
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

ata_delay:
    push rax
    push rdx
    mov dx, ATA_PRIMARIO_BASE + 7
    in al, dx
    in al, dx
    in al, dx
    in al, dx
    pop rdx
    pop rax
    ret

ata_esperar_bsy:
    push rax
    push rcx
    push rdx
    mov rcx, 100000
.loop:
    mov dx, ATA_PRIMARIO_BASE + 7
    in al, dx
    test al, ATA_SR_BSY
    jz .ok
    loop .loop
    stc
    jmp .fim
.ok:
    clc
.fim:
    pop rdx
    pop rcx
    pop rax
    ret

ata_esperar_drq:
    push rax
    push rcx
    push rdx
    mov rcx, 100000
.loop:
    mov dx, ATA_PRIMARIO_BASE + 7
    in al, dx
    test al, ATA_SR_ERR
    jnz .erro
    test al, ATA_SR_BSY
    jnz .cont
    test al, ATA_SR_DRQ
    jnz .ok
.cont:
    loop .loop
.erro:
    stc
    jmp .fim
.ok:
    clc
.fim:
    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; ata_ler_setor
; Entrada: EAX = LBA28, RDI = destino (512 bytes)
; ------------------------------------------------------------
ata_ler_setor:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi

    mov ebx, eax            ; LBA
    call ata_esperar_bsy
    jc .erro

    mov dx, ATA_PRIMARIO_BASE + 6
    mov eax, ebx
    shr eax, 24
    and al, 0x0F
    mov ah, [ata_drive]
    and ah, 0xF0
    or al, ah
    out dx, al

    mov dx, ATA_PRIMARIO_BASE + 2
    mov al, 1
    out dx, al              ; count

    mov dx, ATA_PRIMARIO_BASE + 3
    mov al, bl
    out dx, al
    mov dx, ATA_PRIMARIO_BASE + 4
    mov eax, ebx
    shr eax, 8
    out dx, al
    mov dx, ATA_PRIMARIO_BASE + 5
    mov eax, ebx
    shr eax, 16
    out dx, al

    mov dx, ATA_PRIMARIO_BASE + 7
    mov al, 0x20            ; READ SECTORS
    out dx, al

    call ata_esperar_drq
    jc .erro

    mov dx, ATA_PRIMARIO_BASE + 0
    mov rcx, 256
    rep insw
    clc
    jmp .fim

.erro:
    stc
.fim:
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; ata_escrever_setor
; Entrada: EAX = LBA28, RSI = origem (512 bytes)
; ------------------------------------------------------------
ata_escrever_setor:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi

    mov ebx, eax
    call ata_esperar_bsy
    jc .erro

    mov dx, ATA_PRIMARIO_BASE + 6
    mov eax, ebx
    shr eax, 24
    and al, 0x0F
    mov ah, [ata_drive]
    and ah, 0xF0
    or al, ah
    out dx, al

    mov dx, ATA_PRIMARIO_BASE + 2
    mov al, 1
    out dx, al

    mov dx, ATA_PRIMARIO_BASE + 3
    mov al, bl
    out dx, al
    mov dx, ATA_PRIMARIO_BASE + 4
    mov eax, ebx
    shr eax, 8
    out dx, al
    mov dx, ATA_PRIMARIO_BASE + 5
    mov eax, ebx
    shr eax, 16
    out dx, al

    mov dx, ATA_PRIMARIO_BASE + 7
    mov al, 0x30            ; WRITE SECTORS
    out dx, al

    call ata_esperar_drq
    jc .erro

    mov dx, ATA_PRIMARIO_BASE + 0
    mov rcx, 256
    rep outsw

    ; flush
    mov dx, ATA_PRIMARIO_BASE + 7
    mov al, 0xE7
    out dx, al
    call ata_esperar_bsy
    clc
    jmp .fim

.erro:
    stc
.fim:
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
; ------------------------------------------------------------
; Buffer para copia
; ------------------------------------------------------------
ULTRASA_COPIA_MAX equ 16384
ultrasa_copia_buffer: times ULTRASA_COPIA_MAX db 0

; ------------------------------------------------------------
; ultrasa_formatar_disco
; Formata volume UltraSA no disco ATA (layout pequeno).
; ------------------------------------------------------------
ultrasa_formatar_disco:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi
    push rsi

    cmp byte [ata_presente], 1
    jne .erro

    mov byte [ultrasa_dispositivo_atual], ULTRASA_DEV_DISCO

    ; Superbloco
    mov byte [ultrasa_sb_magic + 0], ULTRASA_MAGIC0
    mov byte [ultrasa_sb_magic + 1], ULTRASA_MAGIC1
    mov byte [ultrasa_sb_magic + 2], ULTRASA_MAGIC2
    mov byte [ultrasa_sb_magic + 3], ULTRASA_MAGIC3
    mov byte [ultrasa_sb_magic + 4], ULTRASA_MAGIC4
    mov byte [ultrasa_sb_magic + 5], ULTRASA_MAGIC5
    mov byte [ultrasa_sb_magic + 6], ULTRASA_MAGIC6
    mov byte [ultrasa_sb_magic + 7], ULTRASA_MAGIC7
    mov word [ultrasa_sb_versao], ULTRASA_VERSAO
    mov word [ultrasa_sb_tamanho_bloco], ULTRASA_TAMANHO_BLOCO
    mov dword [ultrasa_sb_total_blocos], 1024      ; 1MB volume
    mov dword [ultrasa_sb_inicio_bitmap], 1
    mov dword [ultrasa_sb_inicio_raiz], 2
    mov dword [ultrasa_sb_blocos_raiz], 4
    mov dword [ultrasa_sb_inicio_dados], 6
    mov dword [ultrasa_sb_blocos_livres], 1024 - 6

    lea rdi, [ultrasa_sb_nome_volume]
    mov byte [rdi+0], 'M'
    mov byte [rdi+1], 'A'
    mov byte [rdi+2], 'I'
    mov byte [rdi+3], 'L'
    mov byte [rdi+4], 'O'
    mov byte [rdi+5], 'S'
    mov byte [rdi+6], 0

    call ultrasa_sb_para_buffer
    xor eax, eax
    call ultrasa_escrever_bloco
    jc .erro

    ; bitmap
    call ultrasa_zerar_buffer
    mov byte [ultrasa_buffer_bloco], 0x3F
    mov eax, 1
    call ultrasa_escrever_bloco
    jc .erro

    ; raiz zerada
    call ultrasa_zerar_buffer
    mov eax, 2
    call ultrasa_escrever_bloco
    mov eax, 3
    call ultrasa_escrever_bloco
    mov eax, 4
    call ultrasa_escrever_bloco
    mov eax, 5
    call ultrasa_escrever_bloco

    mov byte [ultrasa_montado], 1
    clc
    jmp .fim
.erro:
    stc
.fim:
    pop rsi
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_instalar_boot_disco
; Grava MBR/stage2/nucleo/terminal no disco (área reservada de boot)
; Saída: CF=0 ok
; ------------------------------------------------------------
BOOT_BUFFER equ 0x00120000
BOOT_BUFFER_MAX equ 393216

ultrasa_instalar_boot_disco:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    call ata_inicializar
    cmp byte [ata_presente], 1
    jne .erro

    ; MBR -> LBA 0 (1 setor)
    lea rsi, [nome_boot_mbr]
    mov rdi, BOOT_BUFFER
    mov rcx, 512
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov r8d, eax
    ; zerar resto do setor
    mov rdi, BOOT_BUFFER
    add rdi, r8
    mov rcx, 512
    sub rcx, r8
    xor al, al
    rep stosb
    mov eax, 0
    mov rsi, BOOT_BUFFER
    call ata_escrever_setor
    jc .erro

    ; STAGE2 -> LBA 1 (até 32 setores)
    lea rsi, [nome_boot_stage2]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov r8d, eax
    mov eax, 1
    mov rsi, BOOT_BUFFER
    mov ecx, r8d
    call ultrasa_escrever_buffer_setores
    jc .erro

    ; NUCLEO -> LBA 32
    call ultrasa_zerar_boot_buffer
    lea rsi, [nome_boot_nucleo]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov eax, 32
    mov rsi, BOOT_BUFFER
    mov ecx, 131072
    call ultrasa_escrever_buffer_setores
    jc .erro

    ; TERMINAL -> LBA 288
    call ultrasa_zerar_boot_buffer
    lea rsi, [nome_boot_terminal]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov eax, 288
    mov rsi, BOOT_BUFFER
    mov ecx, 65536
    call ultrasa_escrever_buffer_setores
    jc .erro

    clc
    jmp .fim
.erro:
    stc
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_escrever_buffer_setores
; Entrada: EAX=LBA inicial, RSI=buffer, ECX=tamanho bytes
; ------------------------------------------------------------
ultrasa_escrever_buffer_setores:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push r8
    push r9

    mov r8d, eax        ; lba
    mov r9, rsi         ; buffer
    ; setores = ceil(ecx/512)
    add ecx, 511
    shr ecx, 9
.loop:
    cmp ecx, 0
    je .ok
    mov eax, r8d
    mov rsi, r9
    call ata_escrever_setor
    jc .erro
    add r9, 512
    inc r8d
    dec ecx
    jmp .loop
.ok:
    clc
    jmp .fim
.erro:
    stc
.fim:
    pop r9
    pop r8
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

ultrasa_zerar_boot_buffer:
    push rax
    push rcx
    push rdi
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX/8
    xor rax, rax
    rep stosq
    pop rdi
    pop rcx
    pop rax
    ret

nome_boot_mbr: db 'INICIALIZACAO/MBRDISCO', 0
nome_boot_stage2: db 'INICIALIZACAO/STAGE2', 0
nome_boot_nucleo: db 'NUCLEO', 0
nome_boot_terminal: db 'PROGRAMAS/TERMINAL', 0
nome_boot_interface: db 'INTERFACE/INTERFACE', 0
nome_boot_mbr2: db 'MBRDISCO', 0
nome_boot_stage2b: db 'STAGE2', 0
nome_iso_carregador: db 'INICIALIZACAO/CARREGADOR', 0
nome_iso_instalador: db 'PROGRAMAS/INSTALADOR', 0
nome_iso_logo: db 'IMAGENS/LOGO.JPG', 0

nome_dst_mbr: db 'MBRDISCO', 0
nome_dst_stage2: db 'STAGE2', 0
nome_dst_carregador: db 'CARREGADOR', 0
nome_dst_nucleo: db 'NUCLEO', 0
nome_dst_terminal: db 'TERMINAL', 0
nome_dst_instalador: db 'INSTALADOR', 0
nome_dst_interface: db 'INTERFACE', 0
nome_dst_logo: db 'LOGO.JPG', 0

; ------------------------------------------------------------
; ultrasa_copiar_iso_para_disco
; Copia um arquivo da ISO para o UltraSA (disco montado).
; Entrada: RSI = caminho na ISO, RDI = nome destino no UltraSA
; Saída: CF=0 ok
; ------------------------------------------------------------
ultrasa_copiar_iso_para_disco:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9

    mov r8, rsi             ; iso path
    mov r9, rdi             ; dest name

    ; ler da ISO
    mov rsi, r8
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov rbx, rax            ; tamanho

    ; tentar escrever (arquivo pode não existir)
    mov rsi, r9
    mov rdi, BOOT_BUFFER
    mov rcx, rbx
    call ultrasa_escrever_arquivo
    jnc .ok

    ; criar e tentar novamente
    mov rsi, r9
    mov dl, ULTRASA_TIPO_ARQUIVO
    call ultrasa_criar_entrada
    jc .erro
    mov rsi, r9
    mov rdi, BOOT_BUFFER
    mov rcx, rbx
    call ultrasa_escrever_arquivo
    jc .erro

.ok:
    clc
    jmp .fim
.erro:
    stc
.fim:
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; ultrasa_instalar_sistema_disco
; Faz instalação completa no disco:
; 1) lê arquivos da ISO (ATAPI)
; 2) grava bootloader/kernel/terminal em setores fixos (ATA)
; 3) formata e monta UltraSA no disco
; 4) copia todos os arquivos da ISO para o UltraSA do disco
; Saída: CF=0 ok
; ------------------------------------------------------------
ultrasa_instalar_sistema_disco:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11

    ; ---- MBR ----
    lea rsi, [nome_boot_mbr]
    mov rdi, BOOT_BUFFER
    mov rcx, 512
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    jne .mbr_ok
    lea rsi, [nome_boot_mbr2]
    mov rdi, BOOT_BUFFER
    mov rcx, 512
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
.mbr_ok:
    cmp word [BOOT_BUFFER + 510], 0xAA55
    jne .erro
    call ata_inicializar
    cmp byte [ata_presente], 1
    jne .erro
    mov eax, 0
    mov rsi, BOOT_BUFFER
    call ata_escrever_setor
    jc .erro

    ; ---- STAGE2 ----
    lea rsi, [nome_boot_stage2]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    jne .stage2_ok
    lea rsi, [nome_boot_stage2b]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
.stage2_ok:
    mov r8d, eax
    mov eax, 1
    mov rsi, BOOT_BUFFER
    mov ecx, r8d
    call ultrasa_escrever_buffer_setores
    jc .erro

    ; ---- NUCLEO ----
    call ultrasa_zerar_boot_buffer
    lea rsi, [nome_boot_nucleo]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov eax, 32
    mov rsi, BOOT_BUFFER
    mov ecx, 131072
    call ultrasa_escrever_buffer_setores
    jc .erro

    ; ---- TERMINAL ----
    call ultrasa_zerar_boot_buffer
    lea rsi, [nome_boot_terminal]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov eax, 288
    mov rsi, BOOT_BUFFER
    mov ecx, 65536
    call ultrasa_escrever_buffer_setores
    jc .erro

    ; ---- INSTALADOR (blob para boot por disco) ----
    call ultrasa_zerar_boot_buffer
    lea rsi, [nome_iso_instalador]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov eax, 352
    mov rsi, BOOT_BUFFER
    mov ecx, 131072
    call ultrasa_escrever_buffer_setores
    jc .erro

    ; ---- INTERFACE (blob para boot por disco) ----
    call ultrasa_zerar_boot_buffer
    lea rsi, [nome_boot_interface]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov eax, 480
    mov rsi, BOOT_BUFFER
    mov ecx, 393216
    call ultrasa_escrever_buffer_setores
    jc .erro

    ; ---- CARREGADOR (cópia no disco) ----
    lea rsi, [nome_iso_carregador]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .erro
    mov r8d, eax
    mov eax, 1280
    mov rsi, BOOT_BUFFER
    mov ecx, r8d
    call ultrasa_escrever_buffer_setores
    jc .erro

    ; ---- LOGO.JPG (cópia no disco) ----
    lea rsi, [nome_iso_logo]
    mov rdi, BOOT_BUFFER
    mov rcx, BOOT_BUFFER_MAX
    call ultrasa_iso_ler_arquivo
    cmp rax, 0xFFFFFFFFFFFFFFFF
    je .logo_fim
    mov r8d, eax
    mov eax, 1536
    mov rsi, BOOT_BUFFER
    mov ecx, r8d
    call ultrasa_escrever_buffer_setores
    jc .erro
.logo_fim:

    clc
    jmp .fim
.erro:
    stc
.fim:
    pop r11
    pop r10
    pop r9
    pop r8
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

inst_tam_nucleo:   dd 0
inst_tam_terminal: dd 0
inst_tam_interface: dd 0
inst_tam_mbr:      dd 0
inst_tam_stage2:   dd 0
inst_msg_f1: db ' > Lendo arquivos do sistema...',10,0
inst_msg_f2: db ' > Preparando disco...',10,0
inst_msg_f3: db '',0
inst_msg_f4: db ' > Gravando sistema no disco...',10,0
inst_msg_ok: db ' > Concluido.',10,0
inst_msg_erro: db ' > Erro na instalacao.',10,0
inst_msg_nucleo: db '',0
inst_msg_terminal: db '',0
inst_msg_interface: db '',0
