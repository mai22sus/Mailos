; ============================================================
; Módulo de disco/ISO9660 (leitura via ATAPI PIO)
; Usado pelo núcleo para localizar e carregar o TERMINAL.BIN.
; ============================================================

; Portas IDE primário/secundário
IDE_PRIMARIO_BASE    equ 0x1F0
IDE_PRIMARIO_CTRL    equ 0x3F6
IDE_SECUNDARIO_BASE  equ 0x170
IDE_SECUNDARIO_CTRL  equ 0x376

; Registradores (offset da base)
IDE_REG_DADOS        equ 0
IDE_REG_ERRO         equ 1
IDE_REG_CONTAGEM     equ 2
IDE_REG_LBA1         equ 4
IDE_REG_LBA2         equ 5
IDE_REG_DRIVE        equ 6
IDE_REG_STATUS       equ 7
IDE_REG_COMANDO      equ 7

; Comandos
ATA_CMD_IDENTIFY_PACKET equ 0xA1
ATA_CMD_PACKET          equ 0xA0

; Status bits
ATA_SR_BSY  equ 0x80
ATA_SR_DRQ  equ 0x08
ATA_SR_ERR  equ 0x01

atapi_base:  dw 0
atapi_ctrl:  dw 0
atapi_drive: db 0xA0      ; 0xA0 master, 0xB0 slave
atapi_lba_temp: dd 0
atapi_destino_temp: dq 0

; ------------------------------------------------------------
; disco_inicializar
; Detecta dispositivo ATAPI (CD-ROM)
; Saída: CF=0 se encontrado
; ------------------------------------------------------------
disco_inicializar:
    push rax
    push rcx
    push rdx

    mov word [atapi_base], IDE_PRIMARIO_BASE
    mov word [atapi_ctrl], IDE_PRIMARIO_CTRL
    mov byte [atapi_drive], 0xA0
    call atapi_identificar
    jnc .ok

    mov byte [atapi_drive], 0xB0
    call atapi_identificar
    jnc .ok

    mov word [atapi_base], IDE_SECUNDARIO_BASE
    mov word [atapi_ctrl], IDE_SECUNDARIO_CTRL
    mov byte [atapi_drive], 0xA0
    call atapi_identificar
    jnc .ok

    mov byte [atapi_drive], 0xB0
    call atapi_identificar
    jnc .ok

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
; atapi_identificar
; ------------------------------------------------------------
atapi_identificar:
    push rax
    push rcx
    push rdx

    mov dx, [atapi_base]
    add dx, IDE_REG_DRIVE
    mov al, [atapi_drive]
    out dx, al

    ; atraso 400ns aproximado
    mov rcx, 4
.atraso:
    mov dx, [atapi_base]
    add dx, IDE_REG_STATUS
    in al, dx
    loop .atraso

    ; zerar registros
    xor al, al
    mov dx, [atapi_base]
    add dx, IDE_REG_CONTAGEM
    out dx, al
    mov dx, [atapi_base]
    add dx, IDE_REG_LBA1
    out dx, al
    mov dx, [atapi_base]
    add dx, IDE_REG_LBA2
    out dx, al

    ; IDENTIFY PACKET
    mov dx, [atapi_base]
    add dx, IDE_REG_COMANDO
    mov al, ATA_CMD_IDENTIFY_PACKET
    out dx, al

    mov dx, [atapi_base]
    add dx, IDE_REG_STATUS
    in al, dx
    cmp al, 0
    je .nao
    cmp al, 0xFF
    je .nao

    ; esperar BSY limpar
    mov rcx, 100000
.espera_bsy:
    in al, dx
    test al, ATA_SR_BSY
    jz .bsy_ok
    loop .espera_bsy
    jmp .nao
.bsy_ok:
    test al, ATA_SR_ERR
    jnz .nao

    ; se DRQ, ler dados
    test al, ATA_SR_DRQ
    jz .ok
    mov rcx, 256
.ler:
    mov dx, [atapi_base]
    add dx, IDE_REG_DADOS
    in ax, dx
    loop .ler
.ok:
    clc
    jmp .fim
.nao:
    stc
.fim:
    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; atapi_ler_setor_2048
; Entrada: EAX = LBA (setor 2048), RDI = destino
; Saída: CF=0 ok
; ------------------------------------------------------------
atapi_ler_setor_2048:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    mov [atapi_lba_temp], eax
    mov [atapi_destino_temp], rdi

    ; selecionar drive
    mov dx, [atapi_base]
    add dx, IDE_REG_DRIVE
    mov al, [atapi_drive]
    out dx, al

    ; atraso
    mov dx, [atapi_ctrl]
    in al, dx
    in al, dx
    in al, dx
    in al, dx

    ; features = 0
    mov dx, [atapi_base]
    add dx, IDE_REG_ERRO
    xor al, al
    out dx, al
    ; byte count limit = 2048
    mov dx, [atapi_base]
    add dx, IDE_REG_LBA1
    mov al, 0x00
    out dx, al
    mov dx, [atapi_base]
    add dx, IDE_REG_LBA2
    mov al, 0x08
    out dx, al

    ; PACKET command
    mov dx, [atapi_base]
    add dx, IDE_REG_COMANDO
    mov al, ATA_CMD_PACKET
    out dx, al

    ; esperar DRQ
    mov dx, [atapi_base]
    add dx, IDE_REG_STATUS
    mov rcx, 100000
.espera_drq1:
    in al, dx
    test al, ATA_SR_BSY
    jnz .cont1
    test al, ATA_SR_ERR
    jnz .erro
    test al, ATA_SR_DRQ
    jnz .enviar_pacote
.cont1:
    loop .espera_drq1
    jmp .erro

.enviar_pacote:
    ; Montar pacote READ(12) de 12 bytes
    ; byte 0 = 0xA8, byte1=0
    ; bytes 2-5 = LBA big-endian
    ; bytes 6-9 = count big-endian (1)
    ; bytes 10-11 = 0
    mov dx, [atapi_base]
    add dx, IDE_REG_DADOS

    ; word 0: 0xA8, 0x00 -> out ax envia AL,AH => 0x00A8
    mov ax, 0x00A8
    out dx, ax

    ; word 1: LBA[31:24], LBA[23:16]
    mov eax, [atapi_lba_temp]
    mov bl, al              ; bl = LBA[7:0]
    mov bh, ah              ; bh = LBA[15:8]
    ; precisamos bytes 2,3 = LBA[31:24], LBA[23:16]
    mov eax, [atapi_lba_temp]
    shr eax, 16
    ; agora AL = LBA[23:16], AH = LBA[31:24]
    ; out ax envia AL=LBA[23:16], AH=LBA[31:24] => bytes 2=LBA[23:16]? não
    ; Queremos byte2 = MSB = LBA[31:24], byte3 = LBA[23:16]
    ; out dx,ax => porta recebe AL primeiro (byte baixo do AX) como primeiro byte? 
    ; No PIO ATA, cada OUTSW/OUT AX escreve um word: low byte first.
    ; Então para sequência de bytes [b2,b3] devemos enviar AX = (b3<<8)|b2
    mov ecx, [atapi_lba_temp]
    mov al, cl
    shr ecx, 8
    mov ah, cl
    ; wait - easier build stepwise
    ; rebuild properly:
    jmp .pacote2

.pacote2:
    ; Já enviamos word0. Continuar.
    mov ecx, [atapi_lba_temp]
    ; byte2 = (lba >> 24) & 0xFF, byte3 = (lba >> 16) & 0xFF
    mov eax, ecx
    shr eax, 24
    mov bl, al              ; byte2
    mov eax, ecx
    shr eax, 16
    and eax, 0xFF
    mov bh, al              ; byte3
    mov ax, bx              ; AL=byte2, AH=byte3
    ; mas out dx,ax envia AL primeiro => byte2,byte3 OK
    out dx, ax

    ; word 2: byte4 = LBA[15:8], byte5 = LBA[7:0]
    mov ecx, [atapi_lba_temp]
    mov eax, ecx
    shr eax, 8
    and eax, 0xFF
    mov bl, al              ; byte4
    mov eax, ecx
    and eax, 0xFF
    mov bh, al              ; byte5
    mov ax, bx
    out dx, ax

    ; word 3: byte6=0, byte7=0
    xor ax, ax
    out dx, ax

    ; word 4: byte8=0, byte9=1 (count = 1 block)
    mov ax, 0x0100          ; AL=0x00 (byte8), AH=0x01 (byte9)
    out dx, ax

    ; word 5: byte10=0, byte11=0
    xor ax, ax
    out dx, ax

    ; esperar conclusão da transferência
    mov rdi, [atapi_destino_temp]
    mov rcx, 100000
.espera_drq2:
    mov dx, [atapi_base]
    add dx, IDE_REG_STATUS
    in al, dx
    test al, ATA_SR_BSY
    jnz .cont2
    test al, ATA_SR_ERR
    jnz .erro
    test al, ATA_SR_DRQ
    jnz .ler_dados
.cont2:
    loop .espera_drq2
    jmp .erro

.ler_dados:
    ; ler tamanho real transferido (LBA2:LBA1)
    mov dx, [atapi_base]
    add dx, IDE_REG_LBA2
    in al, dx
    mov ah, al
    mov dx, [atapi_base]
    add dx, IDE_REG_LBA1
    in al, dx
    ; AX = tamanho em bytes
    movzx ecx, ax
    shr ecx, 1              ; palavras

    mov dx, [atapi_base]
    add dx, IDE_REG_DADOS
    rep insw

    ; esperar BSY limpar final
    mov dx, [atapi_base]
    add dx, IDE_REG_STATUS
    mov rcx, 100000
.espera_final:
    in al, dx
    test al, ATA_SR_BSY
    jz .ok
    loop .espera_final

.ok:
    clc
    jmp .fim

.erro:
    stc
.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret
