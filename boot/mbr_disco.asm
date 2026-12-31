; MBR do MailOS (boot por disco)
BITS 16
ORG 0x7C00

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    mov [drive_boot], dl
    sti

    ; carregar stage2 (32 setores) em 0x0000:0x7E00 a partir do LBA 1
    mov si, dap
    mov ah, 0x42
    mov dl, [drive_boot]
    int 0x13
    jc erro

    mov dl, [drive_boot]
    jmp 0x0000:0x7E00

erro:
    mov si, msg
.print:
    lodsb
    cmp al, 0
    je .hang
    mov ah, 0x0E
    int 0x10
    jmp .print
.hang:
    cli
    hlt
    jmp .hang

drive_boot: db 0x80

dap:
    db 0x10
    db 0
    dw 32               ; setores
    dw 0x7E00           ; offset
    dw 0x0000           ; segmento
    dq 1                ; LBA inicial

msg: db 'Erro boot MailOS', 0

times 446-($-$$) db 0
; entrada de partição 1 (ativa)
db 0x80
db 0,2,0
db 0x83
db 0,0,0
dd 1
dd 32768
; entradas 2-4 vazias
times 16*3 db 0
dw 0xAA55
