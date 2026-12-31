; ============================================================
; MailOS - Interface gráfica
; Leitura de teclado (via syscalls)
; ============================================================

SYS_LER_TECLA equ 3

; teclado_aguardar_tecla
; Saída: AL = caractere/tecla
teclado_aguardar_tecla:
    mov rax, SYS_LER_TECLA
    int 0x80
    ret
