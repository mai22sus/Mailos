; MailOS stage2 boot por disco
BITS 16
ORG 0x7E00

%define ENDERECO_INFO_INICIALIZACAO   0x00009000
%define ENDERECO_NUCLEO_ALTO          0x00100000
%define ENDERECO_TERMINAL_ALTO        0x00200000
%define NUCLEO_TMP_LINEAR             0x00010000
%define TERMINAL_TMP_LINEAR           0x00020000
%define NUCLEO_TMP_SEG                0x1000
%define TERMINAL_TMP_SEG              0x2000

NUCLEO_LBA       equ 32
NUCLEO_SETORES   equ 128
TERMINAL_LBA     equ 160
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

    ; habilitar A20 antes de qualquer coisa
    call habilitar_a20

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
    in al, 0x92
    or al, 00000010b
    out 0x92, al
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

BITS 32
modo_protegido_32:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov fs, ax
    mov gs, ax
    mov esp, 0x0009F000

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
