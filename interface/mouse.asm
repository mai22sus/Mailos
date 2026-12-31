; ============================================================
; MailOS - Interface gráfica
; Wrapper de mouse (chama driver no núcleo via syscalls)
; ============================================================

SYS_MOUSE_INICIALIZAR  equ 12
SYS_MOUSE_OBTER_ESTADO equ 13
SYS_MOUSE_FINALIZAR    equ 14

; Estado local (espelho do núcleo)
mouse_x:        dd 0
mouse_y:        dd 0
mouse_botoes:   db 0
mouse_alterado: db 0
mouse_disponivel: db 0
mouse_pad:      db 0

; Struct para syscall (x,y,botoes,alterado,disponivel,reservado)
mouse_estado:
    dd 0 ; x
    dd 0 ; y
    db 0 ; botoes
    db 0 ; alterado
    db 0 ; disponivel
    db 0 ; reservado

; ------------------------------------------------------------
; mouse_inicializar
; ------------------------------------------------------------
mouse_inicializar:
    push rbx
    push rcx
    mov ebx, [fb_info + 12]   ; largura
    mov ecx, [fb_info + 16]   ; altura
    mov rax, SYS_MOUSE_INICIALIZAR
    int 0x80
    cmp rax, 0
    jne .erro
    mov byte [mouse_disponivel], 1
    pop rcx
    pop rbx
    ret
.erro:
    mov byte [mouse_disponivel], 0
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; mouse_atualizar
; ------------------------------------------------------------
mouse_atualizar:
    push rax
    push rbx

    mov byte [mouse_alterado], 0
    cmp byte [mouse_disponivel], 0
    je .fim

    mov rbx, mouse_estado
    mov rax, SYS_MOUSE_OBTER_ESTADO
    int 0x80

    mov eax, [mouse_estado + 0]
    mov [mouse_x], eax
    mov eax, [mouse_estado + 4]
    mov [mouse_y], eax
    mov al, [mouse_estado + 8]
    mov [mouse_botoes], al
    mov al, [mouse_estado + 9]
    mov [mouse_alterado], al
    mov al, [mouse_estado + 10]
    mov [mouse_disponivel], al

.fim:
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; mouse_finalizar
; ------------------------------------------------------------
mouse_finalizar:
    push rax
    mov rax, SYS_MOUSE_FINALIZAR
    int 0x80
    mov byte [mouse_disponivel], 0
    pop rax
    ret
