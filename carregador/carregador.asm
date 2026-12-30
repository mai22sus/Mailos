; ============================================================
; MailOS Beta v0.1 compilação 0.1.2026
; Carregador de inicialização (BIOS tradicional / Legacy BIOS)
; Arquivo: carregador/carregador.asm
; Responsabilidade: inicializar CPU, carregar NUCLEO.BIN da ISO9660
; e transferir execução para o núcleo. Sem funcionalidades do núcleo.
; ============================================================

BITS 16
ORG 0x7C00

inicio_boot:
    jmp inicio_carregador
    nop

; Tabela de informações de boot (preenchida por xorriso/mkisofs com -boot-info-table)
times 8-($-$$) db 0
bi_pvd:       dd 0
bi_lba_boot:  dd 0
bi_tamanho:   dd 0
bi_checksum:  dd 0
bi_reservado: times 40 db 0

; Constantes
ENDERECO_CARREGAMENTO_NUCLEO  equ 0x00100000
ENDERECO_TEMPORARIO           equ 0x00010000   ; segmento 0x1000:0
SEGMENTO_TEMPORARIO           equ 0x1000
ENDERECO_INFO_INICIALIZACAO   equ 0x00009000
TAMANHO_SETOR                 equ 2048          ; setor ISO9660
SETORES_POR_LEITURA           equ 1

inicio_carregador:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti

    ; Salvar unidade de boot fornecida pela BIOS
    mov [unidade_boot], dl

    ; Exibir mensagem inicial
    mov si, mensagem_iniciando
    call imprimir_texto_16

    ; Habilitar A20
    call habilitar_a20

    ; Carregar Descritor de Volume Primário (LBA 16)
    mov eax, 16
    mov cx, 1
    mov bx, SEGMENTO_TEMPORARIO
    mov di, 0x0000
    call ler_setores_lba

    ; Verificar assinatura "CD001"
    mov ax, SEGMENTO_TEMPORARIO
    mov ds, ax
    mov si, 1
    mov di, assinatura_cd001
    push cs
    pop es
    mov cx, 5
    call comparar_cadeia_ds_si_es_di
    jc erro_iso_invalida

    ; Ler tamanho e LBA do diretório raiz do PVD
    ; PVD: root directory record começa no offset 156
    ; Directory Record: extent LBA (little-endian) no offset 2 (4 bytes)
    ;                  data length no offset 10 (4 bytes)
    mov ax, SEGMENTO_TEMPORARIO
    mov ds, ax
    mov eax, [156 + 2]        ; LBA do diretório raiz
    mov [cs:lba_raiz], eax
    mov eax, [156 + 10]       ; tamanho do diretório raiz
    mov [cs:tamanho_raiz], eax

    ; Calcular quantos setores (2048 bytes) ler para o diretório raiz
    add eax, 2047
    shr eax, 11               ; dividir por 2048
    cmp eax, 0
    jne .tamanho_ok
    mov eax, 1
.tamanho_ok:
    mov [cs:setores_raiz], ax

    ; Ler diretório raiz
    push cs
    pop ds
    mov eax, [lba_raiz]
    mov cx, [setores_raiz]
    mov bx, SEGMENTO_TEMPORARIO
    mov di, 0x0000
    call ler_setores_lba

    ; Procurar arquivo NUCLEO.BIN no diretório raiz
    push cs
    pop ds
    mov si, nome_nucleo
    mov word [tamanho_nome_alvo], nome_nucleo_fim - nome_nucleo
    call procurar_arquivo_no_diretorio
    jc erro_nucleo_nao_encontrado

    ; EAX = LBA do arquivo, ECX = tamanho do arquivo
    mov [lba_nucleo], eax
    mov [tamanho_nucleo], ecx

    ; Carregar o núcleo em 0x00100000
    mov si, mensagem_carregando_nucleo
    call imprimir_texto_16

    mov eax, [lba_nucleo]
    mov ecx, [tamanho_nucleo]
    mov edi, ENDERECO_CARREGAMENTO_NUCLEO
    call carregar_arquivo_para_memoria_alta

    ; Preparar informações para o núcleo
    push cs
    pop ds
    mov ax, 0
    mov es, ax
    mov di, ENDERECO_INFO_INICIALIZACAO
    mov eax, [lba_raiz]
    mov [es:di + 0], eax          ; lba_raiz
    mov eax, [tamanho_raiz]
    mov [es:di + 4], eax          ; tamanho_raiz
    mov al, [unidade_boot]
    mov [es:di + 8], al           ; unidade_boot
    mov byte [es:di + 9], 0       ; reservado

    ; Carregar GDT e entrar em modo protegido e depois long mode
    mov si, mensagem_iniciando_modo64
    call imprimir_texto_16

    cli
    lgdt [gdt_descritor]

    ; Habilitar modo protegido
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    jmp 0x08:modo_protegido_32

; ------------------------------------------------------------
; Rotina: imprimir_texto_16
; Entrada: SI = ponteiro para string terminada em 0 (CS:SI)
; ------------------------------------------------------------
imprimir_texto_16:
    push ax
    push si
.loop:
    lodsb
    cmp al, 0
    je .fim
    mov ah, 0x0E
    mov bh, 0
    mov bl, 0x07
    int 0x10
    jmp .loop
.fim:
    pop si
    pop ax
    ret

; ------------------------------------------------------------
; Rotina: habilitar_a20
; ------------------------------------------------------------
habilitar_a20:
    push ax
    in al, 0x64
.wait1:
    test al, 2
    jnz .wait1
    mov al, 0xD1
    out 0x64, al
.wait2:
    in al, 0x64
    test al, 2
    jnz .wait2
    mov al, 0xDF
    out 0x60, al
    pop ax
    ret

; ------------------------------------------------------------
; Rotina: ler_setores_lba
; Lê setores de 2048 bytes da unidade de boot usando INT 13h AH=42h
; Entrada: EAX = LBA, CX = quantidade de setores (2048B), BX = segmento destino, DI = offset destino
; ------------------------------------------------------------
ler_setores_lba:
    pushad
    push ds
    push es

    mov [dap_lba], eax
    mov [dap_quantidade], cx
    mov [dap_offset], di
    mov [dap_segmento], bx
    mov word [dap_tamanho], 0x0010

    push cs
    pop ds
    mov si, dap
    mov dl, [unidade_boot]
    mov ah, 0x42
    int 0x13
    jc erro_disco

    pop es
    pop ds
    popad
    ret

; ------------------------------------------------------------
; Rotina: comparar_cadeia_ds_si_es_di
; Compara CX bytes
; Retorna CF=0 se igual, CF=1 se diferente
; ------------------------------------------------------------
comparar_cadeia_ds_si_es_di:
    push ax
    push si
    push di
    push cx
.loop:
    mov al, [ds:si]
    mov ah, [es:di]
    cmp al, ah
    jne .diferente
    inc si
    inc di
    dec cx
    jnz .loop
    clc
    jmp .fim
.diferente:
    stc
.fim:
    pop cx
    pop di
    pop si
    pop ax
    ret

; ------------------------------------------------------------
; Rotina: procurar_arquivo_no_diretorio
; Procura um arquivo no diretório raiz (já carregado em SEGMENTO_TEMPORARIO:0)
; Entrada: DS:SI = nome alvo (ASCII), [tamanho_nome_alvo] = tamanho
; Saída: CF=0 e EAX=LBA, ECX=tamanho se encontrado; CF=1 se não
; ------------------------------------------------------------
procurar_arquivo_no_diretorio:
    push bx
    push dx
    push di
    push es
    push bp

    mov ax, SEGMENTO_TEMPORARIO
    mov es, ax
    xor di, di                ; offset atual no diretório
    mov bx, [tamanho_raiz]    ; limite (bytes) - usa low word (suficiente)

.proximo_registro:
    cmp di, bx
    jae .nao_encontrado

    mov al, [es:di]           ; tamanho do registro
    cmp al, 0
    jne .registro_valido
    ; pular para próximo setor (alinhamento de 2048)
    mov ax, di
    and ax, 0x07FF
    jz .nao_encontrado
    mov dx, 2048
    sub dx, ax
    add di, dx
    jmp .proximo_registro

.registro_valido:
    movzx cx, byte [es:di + 32] ; tamanho do identificador
    cmp cx, [tamanho_nome_alvo]
    jne .avancar

    ; comparar nome
    push si
    push di
    push cx
    lea di, [di + 33]
    ; DS:SI = alvo, ES:DI = nome no registro
.compara_nome:
    mov al, [ds:si]
    mov ah, [es:di]
    cmp al, ah
    jne .nome_diferente
    inc si
    inc di
    dec cx
    jnz .compara_nome
    ; achou
    pop cx
    pop di
    pop si
    mov eax, [es:di + 2]      ; LBA extent
    mov ecx, [es:di + 10]     ; tamanho
    clc
    jmp .fim

.nome_diferente:
    pop cx
    pop di
    pop si

.avancar:
    movzx ax, byte [es:di]
    add di, ax
    jmp .proximo_registro

.nao_encontrado:
    stc
.fim:
    pop bp
    pop es
    pop di
    pop dx
    pop bx
    ret

; ------------------------------------------------------------
; Rotina: carregar_arquivo_para_memoria_alta
; Carrega arquivo da ISO para memória física acima de 1MB
; Entrada: EAX = LBA inicial, ECX = tamanho em bytes, EDI = endereço físico destino
; Usa buffer temporário em 0x10000 e modo irreal para copiar
; ------------------------------------------------------------
carregar_arquivo_para_memoria_alta:
    pushad
    push ds
    push es

    ; calcular setores
    mov ebx, ecx
    add ebx, 2047
    shr ebx, 11              ; setores de 2048
    cmp ebx, 0
    jne .setores_ok
    mov ebx, 1
.setores_ok:
    mov [cs:setores_arquivo], ebx
    mov [cs:lba_atual], eax
    mov [cs:destino_alto], edi

.proximo_setor:
    cmp dword [cs:setores_arquivo], 0
    je .concluido

    ; ler 1 setor para 0x1000:0000
    push cs
    pop ds
    mov eax, [lba_atual]
    mov cx, 1
    mov bx, SEGMENTO_TEMPORARIO
    mov di, 0x0000
    call ler_setores_lba

    ; copiar 2048 bytes de 0x10000 para destino_alto usando modo irreal
    call copiar_buffer_para_alto

    add dword [cs:lba_atual], 1
    add dword [cs:destino_alto], 2048
    dec dword [cs:setores_arquivo]
    jmp .proximo_setor

.concluido:
    pop es
    pop ds
    popad
    ret

; ------------------------------------------------------------
; Rotina: copiar_buffer_para_alto
; Copia 2048 bytes de 0x00010000 para [destino_alto]
; Entra brevemente em modo protegido para usar endereçamento 32-bit flat
; ------------------------------------------------------------
copiar_buffer_para_alto:
    pushad
    push ds
    push es
    mov [cs:salvar_sp], sp

    cli
    lgdt [gdt_descritor]
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    jmp 0x08:.pm_copia

BITS 32
.pm_copia:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    movzx esp, word [salvar_sp]

    mov esi, 0x00010000
    mov edi, [destino_alto]
    mov ecx, 2048 / 4
    rep movsd

    ; voltar para real mode via segmento de código 16-bit
    jmp 0x20:.pm16

BITS 16
.pm16:
    mov ax, 0x18
    mov ds, ax
    mov es, ax
    mov ss, ax

    mov eax, cr0
    and eax, 0xFFFFFFFE
    mov cr0, eax
    jmp 0x0000:.real_retorno

.real_retorno:
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, [cs:salvar_sp]
    sti

    pop es
    pop ds
    popad
    ret

; ------------------------------------------------------------
; Erros
; ------------------------------------------------------------
erro_disco:
    mov si, mensagem_erro_disco
    call imprimir_texto_16
    jmp parar

erro_iso_invalida:
    mov si, mensagem_erro_iso
    call imprimir_texto_16
    jmp parar

erro_nucleo_nao_encontrado:
    mov si, mensagem_erro_nucleo
    call imprimir_texto_16
    jmp parar

parar:
    cli
.hlt:
    hlt
    jmp .hlt

; ------------------------------------------------------------
; Modo protegido 32-bit: preparar paginação e entrar em long mode
; ------------------------------------------------------------
BITS 32
modo_protegido_32:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov fs, ax
    mov gs, ax
    mov esp, 0x0009F000

    ; Limpar tabelas de paginação (16 KB em 0x1000)
    mov edi, 0x00001000
    xor eax, eax
    mov ecx, 4096            ; 16KB / 4
    rep stosd

    ; PML4[0] -> PDPT
    mov edi, 0x00001000
    mov eax, 0x00002007      ; presente + escrita + usuario (controle real no PDE)
    mov [edi], eax

    ; PDPT[0] -> PD
    mov edi, 0x00002000
    mov eax, 0x00003007      ; presente + escrita + usuario (controle real no PDE)
    mov [edi], eax

    ; PD[0] e PD[1] -> páginas de 2MB (identity map primeiros 4MB)
    mov edi, 0x00003000
    mov eax, 0x00000083      ; presente + escrita + página 2MB
    mov [edi], eax           ; 0x00000000 - 0x001FFFFF
    mov eax, 0x00200083
    mov [edi + 8], eax       ; 0x00200000 - 0x003FFFFF

    ; Carregar CR3 com PML4
    mov eax, 0x00001000
    mov cr3, eax

    ; Habilitar PAE (CR4.PAE = bit 5)
    mov eax, cr4
    or eax, 1 << 5
    mov cr4, eax

    ; Habilitar Long Mode no EFER MSR (bit 8)
    mov ecx, 0xC0000080
    rdmsr
    or eax, 1 << 8
    wrmsr

    ; Habilitar paginação (CR0.PG = bit 31) (mantém PE)
    mov eax, cr0
    or eax, 1 << 31
    mov cr0, eax

    ; Saltar para modo longo 64-bit
    jmp 0x28:modo_longo_64

BITS 64
modo_longo_64:
    mov ax, 0x30
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov fs, ax
    mov gs, ax
    mov rsp, 0x0009F000

    ; Passar informações de boot
    mov rdi, ENDERECO_INFO_INICIALIZACAO

    ; Saltar para o núcleo carregado em 1MB
    mov rax, ENDERECO_CARREGAMENTO_NUCLEO
    jmp rax

; ------------------------------------------------------------
; Dados
; ------------------------------------------------------------
BITS 16

unidade_boot:       db 0
lba_raiz:           dd 0
tamanho_raiz:       dd 0
setores_raiz:       dw 0
lba_nucleo:         dd 0
tamanho_nucleo:     dd 0
lba_atual:          dd 0
destino_alto:       dd 0
setores_arquivo:    dd 0
tamanho_nome_alvo:  dw 0
salvar_sp:          dw 0

nome_nucleo:        db 'NUCLEO.;1'
nome_nucleo_fim:

assinatura_cd001:   db 'CD001'

mensagem_iniciando:          db 'MailOS: carregador iniciado...', 13, 10, 0
mensagem_carregando_nucleo:  db 'MailOS: carregando nucleo...', 13, 10, 0
mensagem_iniciando_modo64:   db 'MailOS: entrando em modo 64 bits...', 13, 10, 0
mensagem_erro_disco:         db 'ERRO: falha ao ler disco.', 13, 10, 0
mensagem_erro_iso:           db 'ERRO: ISO9660 invalida.', 13, 10, 0
mensagem_erro_nucleo:        db 'ERRO: NUCLEO nao encontrado.', 13, 10, 0

; DAP (Disk Address Packet) para INT 13h AH=42h
dap:
dap_tamanho:      dw 0x0010
dap_quantidade:   dw 0
dap_offset:       dw 0
dap_segmento:     dw 0
dap_lba:          dq 0

; ------------------------------------------------------------
; GDT
; ------------------------------------------------------------
align 8
gdt_inicio:
    dq 0x0000000000000000          ; 0x00: nulo
    dq 0x00CF9A000000FFFF          ; 0x08: código 32-bit
    dq 0x00CF92000000FFFF          ; 0x10: dados 32-bit
    dq 0x000092000000FFFF          ; 0x18: dados 16-bit
    dq 0x00009A000000FFFF          ; 0x20: código 16-bit
    dq 0x00AF9A000000FFFF          ; 0x28: código 64-bit (L=1, D=0)
    dq 0x00AF92000000FFFF          ; 0x30: dados 64-bit
gdt_fim:

gdt_descritor:
    dw gdt_fim - gdt_inicio - 1
    dd gdt_inicio

; Preenchimento para 2048 bytes (tamanho do setor ISO)
times 2048 - ($ - $$) db 0
