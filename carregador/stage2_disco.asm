; MailOS stage2 boot por disco
BITS 16
ORG 0x7E00

%define ENDERECO_INFO_INICIALIZACAO   0x00009000
%define ENDERECO_NUCLEO_ALTO          0x00100000
%define ENDERECO_TERMINAL_ALTO        0x00200000
%define NUCLEO_TMP_LINEAR             0x00010000
%define TERMINAL_TMP_LINEAR           0x00040000
%define NUCLEO_TMP_SEG                0x1000
%define TERMINAL_TMP_SEG              0x4000

NUCLEO_LBA       equ 32
NUCLEO_SETORES   equ 256
TERMINAL_LBA     equ 288
TERMINAL_SETORES equ 64

inicio:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    mov [drive_boot], dl
    sti

    mov si, msg_boot
    call print

    ; salvar fonte 8x16
    push ds
    push es
    mov ax, 0x1130
    mov bh, 6
    int 0x10
    mov ax, es
    mov [fonte_seg], ax
    mov [fonte_off], bp
    pop es
    pop ds

    ; preparar info boot
    mov di, ENDERECO_INFO_INICIALIZACAO
    mov cx, 128
    xor ax, ax
    rep stosw
    mov dword [ENDERECO_INFO_INICIALIZACAO + 44], 0xB007D15C
    mov word [ENDERECO_INFO_INICIALIZACAO + 0], 3
    mov ax, [fonte_seg]
    mov [ENDERECO_INFO_INICIALIZACAO + 38], ax
    mov ax, [fonte_off]
    mov [ENDERECO_INFO_INICIALIZACAO + 40], ax

    ; configurar framebuffer VBE (info para interface gráfica)
    call configurar_framebuffer_vbe

    ; habilitar A20 antes de qualquer coisa
    call habilitar_a20

    ; Coletar mapa de memória E820
    call coletar_e820

    ; carregar NUCLEO para 0x10000 (real mode)
    mov si, msg_nucleo
    call print
    mov eax, NUCLEO_LBA
    mov ecx, NUCLEO_SETORES
    mov bx, NUCLEO_TMP_SEG
    call carregar_lbas_para_segmento

    ; carregar TERMINAL para 0x20000
    mov si, msg_terminal
    call print
    mov eax, TERMINAL_LBA
    mov ecx, TERMINAL_SETORES
    mov bx, TERMINAL_TMP_SEG
    call carregar_lbas_para_segmento

    ; entrar em modo protegido e copiar para memória alta
    cli
    lgdt [gdt_ptr]
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    jmp 0x08:modo_protegido_32

; ------------------------------------------------------------
; carregar_lbas_para_segmento
; EAX=lba inicial, ECX=quantidade setores, BX=segmento destino
; ------------------------------------------------------------
carregar_lbas_para_segmento:
    push ax
    push bx
    push cx
    push dx
    push si
.loop:
    cmp ecx, 0
    je .fim
    push ecx
    push eax
    push bx

    mov [dap_lba], eax
    mov word [dap_count], 1
    mov word [dap_off], 0
    mov [dap_seg], bx
    mov si, dap
    mov ah, 0x42
    mov dl, [drive_boot]
    int 0x13
    jc erro_disco

    pop bx
    pop eax
    pop ecx
    add eax, 1
    add bx, 0x20        ; +512 bytes = +0x20 segmentos
    dec ecx
    jmp .loop
.fim:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

habilitar_a20:
    push ax
    ; Tenta BIOS (INT 15h)
    mov ax, 0x2401
    int 0x15

    ; Tenta controlador de teclado (8042)
    in al, 0x64
.kbd_wait1:
    test al, 2
    jnz .kbd_wait1
    mov al, 0xD1
    out 0x64, al
.kbd_wait2:
    in al, 0x64
    test al, 2
    jnz .kbd_wait2
    mov al, 0xDF
    out 0x60, al

    ; Tenta Fast A20 (porta 0x92)
    in al, 0x92
    or al, 00000010b
    out 0x92, al
    pop ax
    ret

; ------------------------------------------------------------
; coletar_e820 (real mode) -> 0x0000:0x8000
; ------------------------------------------------------------
coletar_e820:
    pushad
    push es
    push ds
    xor ax, ax
    mov es, ax
    mov di, 0x0508
    mov dword [es:0x0500], 0
    mov dword [es:0x0504], 0
    xor ebx, ebx
    xor bp, bp
.next:
    mov eax, 0xE820
    mov ecx, 24
    mov edx, 0x534D4150
    int 0x15
    jc .done
    cmp eax, 0x534D4150
    jne .done
    cmp ecx, 20
    jb .skip
    cmp ecx, 24
    jae .size_ok
    mov dword [es:di + 20], 1
.size_ok:
    add di, 24
    inc bp
    cmp bp, 32
    jae .done
.skip:
    cmp ebx, 0
    jne .next
.done:
    mov [es:0x0500], bp
    pop ds
    pop es
    popad
    ret

erro_disco:
    mov si, msg_erro
    call print
    cli
.h: hlt
    jmp .h

print:
    lodsb
    cmp al, 0
    je .f
    mov ah, 0x0E
    int 0x10
    jmp print
.f: ret

drive_boot: db 0
fonte_seg: dw 0
fonte_off: dw 0

dap:
    db 0x10
    db 0
dap_count: dw 0
dap_off:   dw 0
dap_seg:   dw 0
dap_lba:   dq 0

msg_boot:    db 'MailOS boot disco...',13,10,0
msg_nucleo:  db 'Carregando nucleo...',13,10,0
msg_terminal:db 'Carregando terminal...',13,10,0
msg_erro:    db 'Erro disco!',13,10,0
msg_sem_long_mode: db 'ERRO: CPU sem suporte a modo longo (x86_64).',0

align 8
gdt_inicio:
    dq 0
    dq 0x00CF9A000000FFFF ; 0x08 code32
    dq 0x00CF92000000FFFF ; 0x10 data32
    dq 0x000F92000000FFFF ; 0x18 data16
    dq 0x00AF9A000000FFFF ; 0x20 code64
    dq 0x00AF92000000FFFF ; 0x28 data64
gdt_fim:

gdt_ptr:
    dw gdt_fim - gdt_inicio - 1
    dd gdt_inicio

 ; ------------------------------------------------------------
; configurar_framebuffer_vbe
; ------------------------------------------------------------
configurar_framebuffer_vbe:
    pushad
    push ds
    push es

    ; Obter ponteiro da fonte VGA 8x16 e salvar no boot info
    push ds
    push es
    push bp
    mov ax, 0x1130
    mov bh, 0x06
    int 0x10
    mov ax, es
    mov dx, bp
    pop bp
    pop es
    pop ds
    push ax
    push dx
    push cx
    xor ax, ax
    mov es, ax
    mov di, ENDERECO_INFO_INICIALIZACAO
    pop cx
    pop dx
    pop ax
    mov [es:di + 38], ax
    mov [es:di + 40], dx
    mov word [es:di + 42], 16

    push cs
    pop ds

    mov si, vbe_modos_tentativa
.tentar_modo:
    mov cx, [cs:si]
    cmp cx, 0xFFFF
    je .falha
    mov [cs:vbe_modo_escolhido], cx
    call vbe_tentar_modo
    jnc .sucesso
    add si, 2
    jmp .tentar_modo

.sucesso:
    pop es
    pop ds
    popad
    ret

.falha:
    pop es
    pop ds
    popad
    ret

vbe_tentar_modo:
    pushad
    push es
    push ds

    push cs
    pop ds
    xor ax, ax
    mov es, ax
    mov di, 0x7600
    mov ax, 0x4F01
    int 0x10
    cmp ax, 0x004F
    jne .nao

    mov ax, [es:di + 0]
    test ax, 0x0080
    jz .nao
    mov al, [es:di + 27]
    cmp al, 6
    jne .nao
    mov al, [es:di + 25]
    cmp al, 32
    je .bpp_ok
    cmp al, 24
    je .bpp_ok
    jmp .nao
.bpp_ok:
    mov ax, [es:di + 18]
    cmp ax, 640
    jb .nao
    mov ax, [es:di + 20]
    cmp ax, 480
    jb .nao

    mov ax, 0
    mov ds, ax
    mov si, ENDERECO_INFO_INICIALIZACAO

    mov word [ds:si + 10], 1
    mov eax, [es:di + 40]
    mov [ds:si + 12], eax
    movzx eax, word [es:di + 16]
    mov [ds:si + 16], eax
    movzx eax, word [es:di + 18]
    mov [ds:si + 20], eax
    movzx eax, word [es:di + 20]
    mov [ds:si + 24], eax
    mov al, [es:di + 25]
    mov [ds:si + 28], al
    mov byte [ds:si + 29], 1
    mov al, [es:di + 32]
    mov [ds:si + 30], al
    mov al, [es:di + 31]
    mov [ds:si + 31], al
    mov al, [es:di + 34]
    mov [ds:si + 32], al
    mov al, [es:di + 33]
    mov [ds:si + 33], al
    mov al, [es:di + 36]
    mov [ds:si + 34], al
    mov al, [es:di + 35]
    mov [ds:si + 35], al
    movzx eax, word [es:di + 16]
    movzx edx, word [es:di + 20]
    mul edx
    mov [ds:si + 36], eax

    pop ds
    pop es
    popad
    clc
    ret

.nao:
    pop ds
    pop es
    popad
    stc
    ret

vbe_modos_tentativa:
    dw 0x0115, 0x0118, 0x0112, 0xFFFF
vbe_modo_escolhido:
    dw 0

BITS 32
modo_protegido_32:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov fs, ax
    mov gs, ax
    mov esp, 0x0009F000

    ; Verificar suporte a CPUID e Long Mode (evita reboot em CPU 32-bit)
    pushfd
    pop eax
    mov ecx, eax
    xor eax, 1 << 21
    push eax
    popfd
    pushfd
    pop eax
    push ecx
    popfd
    xor eax, ecx
    jz .sem_long_mode

    mov eax, 0x80000000
    cpuid
    cmp eax, 0x80000001
    jb .sem_long_mode

    mov eax, 0x80000001
    cpuid
    test edx, 1 << 29
    jz .sem_long_mode

    ; copiar NUCLEO de 0x10000 -> 0x100000
    mov esi, NUCLEO_TMP_LINEAR
    mov edi, ENDERECO_NUCLEO_ALTO
    mov ecx, (NUCLEO_SETORES * 512) / 4
    rep movsd

    ; copiar TERMINAL de 0x20000 -> 0x200000
    mov esi, TERMINAL_TMP_LINEAR
    mov edi, ENDERECO_TERMINAL_ALTO
    mov ecx, (TERMINAL_SETORES * 512) / 4
    rep movsd

    ; limpar tabelas de paginação
    mov edi, 0x00001000
    xor eax, eax
    mov ecx, 6144
    rep stosd

    ; PML4
    mov dword [0x00001000], 0x00002007
    ; PDPT
    mov dword [0x00002000], 0x00003007
    mov dword [0x00002008], 0x00004007
    mov dword [0x00002010], 0x00005007
    mov dword [0x00002018], 0x00006007
    ; PD0 identity 4MB
    mov dword [0x00003000], 0x00000083
    mov dword [0x00003008], 0x00200083

    ; Mapear framebuffer (identity map) se disponível
    mov eax, [ENDERECO_INFO_INICIALIZACAO + 12] ; fb_endereco
    cmp eax, 0
    je .sem_fb_map
    movzx ebx, word [ENDERECO_INFO_INICIALIZACAO + 10]
    test bx, 1
    jz .sem_fb_map

    mov [fb_map_endereco], eax
    mov ecx, eax
    and ecx, 0xFFE00000
    mov [fb_map_base], ecx
    mov edx, [ENDERECO_INFO_INICIALIZACAO + 36] ; fb_tamanho_bytes
    mov esi, eax
    sub esi, ecx
    add edx, esi
    add edx, 0x1FFFFF
    shr edx, 21
    cmp edx, 0
    jne .fb_paginas_ok
    mov edx, 1
.fb_paginas_ok:
    cmp edx, 32
    jbe .fb_paginas_limite
    mov edx, 32
.fb_paginas_limite:
    mov [fb_map_paginas], edx

.fb_map_loop:
    mov edx, [fb_map_paginas]
    cmp edx, 0
    je .sem_fb_map
    mov ecx, [fb_map_base]
    mov eax, ecx
    shr eax, 30
    and eax, 3
    mov ebx, ecx
    shr ebx, 21
    and ebx, 511
    mov esi, eax
    shl esi, 12
    add esi, 0x00003000
    shl ebx, 3
    add esi, ebx
    mov edi, ecx
    or edi, 0x00000087
    mov [esi], edi
    add dword [fb_map_base], 0x00200000
    dec dword [fb_map_paginas]
    jmp .fb_map_loop

.sem_fb_map:
    ; CR3
    mov eax, 0x00001000
    mov cr3, eax
    ; PAE
    mov eax, cr4
    or eax, 1 << 5
    mov cr4, eax
    ; LME
    mov ecx, 0xC0000080
    rdmsr
    or eax, 1 << 8
    wrmsr
    ; PG
    mov eax, cr0
    or eax, 1 << 31
    mov cr0, eax

    jmp 0x20:modo_longo_64

.sem_long_mode:
    ; Mensagem de erro em VGA texto (CPU sem suporte a 64-bit)
    mov edi, 0xB8000
    mov esi, msg_sem_long_mode
    mov ah, 0x4F
.msl_loop:
    lodsb
    cmp al, 0
    je .msl_halt
    stosw
    jmp .msl_loop
.msl_halt:
    cli
    hlt
    jmp .msl_halt

BITS 64
modo_longo_64:
    mov ax, 0x28
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov fs, ax
    mov gs, ax
    mov rsp, 0x0009F000

    mov rdi, ENDERECO_INFO_INICIALIZACAO
    mov rax, ENDERECO_NUCLEO_ALTO
    jmp rax

fb_map_endereco: dd 0
fb_map_base:     dd 0
fb_map_paginas:  dd 0
