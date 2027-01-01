; ============================================================
; Driver de mouse PS/2 no núcleo (IRQ12 + syscalls)
; Inicializa controlador/mouse, recebe bytes por IRQ12 e monta pacotes.
; ============================================================

TAMANHO_BUFFER_MOUSE equ 256

; buffer de bytes crus (IRQ12)
mouse_buffer:      times TAMANHO_BUFFER_MOUSE db 0
mouse_buf_inicio:  dq 0
mouse_buf_fim:     dq 0
mouse_buf_qtd:     dq 0

; estado do mouse
mouse_x:            dd 0
mouse_y:            dd 0
mouse_botoes:       db 0
mouse_pacote:       db 0, 0, 0
mouse_pacote_indice: db 0
mouse_disponivel:   db 0
mouse_alterado:     db 0
mouse_limites_x:    dd 640
mouse_limites_y:    dd 480

; ------------------------------------------------------------
; Inicialização do buffer/estado
; ------------------------------------------------------------
mouse_kernel_inicializar:
    push rax
    mov qword [mouse_buf_inicio], 0
    mov qword [mouse_buf_fim], 0
    mov qword [mouse_buf_qtd], 0
    mov dword [mouse_x], 0
    mov dword [mouse_y], 0
    mov byte [mouse_botoes], 0
    mov byte [mouse_pacote_indice], 0
    mov byte [mouse_disponivel], 0
    mov byte [mouse_alterado], 0
    pop rax
    ret

; Entrada: BL = byte
mouse_kernel_buffer_colocar:
    push rax
    push rbx
    push rcx
    push rdx

    mov rcx, [mouse_buf_qtd]
    cmp rcx, TAMANHO_BUFFER_MOUSE
    jae .cheio

    mov rdx, [mouse_buf_fim]
    mov [mouse_buffer + rdx], bl
    inc rdx
    cmp rdx, TAMANHO_BUFFER_MOUSE
    jb .ok
    xor rdx, rdx
.ok:
    mov [mouse_buf_fim], rdx
    inc qword [mouse_buf_qtd]

.cheio:
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; Saída: AL = byte, AH = 1 se ok / 0 se vazio
mouse_kernel_ler_byte:
    push rbx
    push rcx
    push rdx

    mov rcx, [mouse_buf_qtd]
    cmp rcx, 0
    je .vazio

    mov rbx, [mouse_buf_inicio]
    mov al, [mouse_buffer + rbx]
    inc rbx
    cmp rbx, TAMANHO_BUFFER_MOUSE
    jb .ok
    xor rbx, rbx
.ok:
    mov [mouse_buf_inicio], rbx
    dec qword [mouse_buf_qtd]
    mov ah, 1
    jmp .fim

.vazio:
    xor al, al
    xor ah, ah
.fim:
    pop rdx
    pop rcx
    pop rbx
    ret

mouse_kernel_ha_byte:
    mov rax, [mouse_buf_qtd]
    cmp rax, 0
    je .nao
    mov al, 1
    ret
.nao:
    xor al, al
    ret

; ------------------------------------------------------------
; Helpers PS/2 (núcleo)
; ------------------------------------------------------------
mouse_esperar_entrada_vazia:
    push rax
    push rcx
    mov rcx, 100000
.laco:
    in al, 0x64
    test al, 0x02
    jz .ok
    pause
    loop .laco
    stc
    pop rcx
    pop rax
    ret
.ok:
    clc
    pop rcx
    pop rax
    ret

mouse_esperar_saida:
    push rax
    push rcx
    mov rcx, 100000
.laco:
    in al, 0x64
    test al, 0x01
    jnz .ok
    pause
    loop .laco
    stc
    pop rcx
    pop rax
    ret
.ok:
    clc
    pop rcx
    pop rax
    ret

mouse_ler_dado:
    call mouse_esperar_saida
    jc .fim
    in al, 0x60
    clc
.fim:
    ret

mouse_enviar_comando_controlador:
    push rax
    call mouse_esperar_entrada_vazia
    pop rax
    out 0x64, al
    ret

mouse_enviar_dado:
    push rax
    call mouse_esperar_entrada_vazia
    pop rax
    out 0x60, al
    ret

mouse_ler_resposta_mouse:
    push rcx
    mov rcx, 200000
.laco:
    in al, 0x64
    test al, 0x01
    jz .continua
    test al, 0x20
    jz .teclado
    in al, 0x60
    cmp al, 0xFA
    je .ok
    cmp al, 0xAA
    je .ok
    cmp al, 0x00
    je .ok
    cmp al, 0xFE
    je .ok
    jmp .continua
.teclado:
    ; deixa IRQ1 tratar depois; apenas pausa
    pause
.continua:
    loop .laco
    stc
    pop rcx
    ret
.ok:
    clc
    pop rcx
    ret

mouse_enviar_para_mouse:
    push rbx
    mov bl, al
    mov al, 0xD4
    call mouse_enviar_comando_controlador
    mov al, bl
    call mouse_enviar_dado
    call mouse_ler_resposta_mouse
    pop rbx
    ret

mouse_drenar_buffer:
    push rax
    push rcx
    mov rcx, 64
.laco:
    in al, 0x64
    test al, 0x01
    jz .fim
    test al, 0x20
    jz .fim
    in al, 0x60
    loop .laco
.fim:
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; mouse_driver_inicializar
; Entrada: EBX = largura, ECX = altura
; Saída: RAX = 0 ok
; ------------------------------------------------------------
mouse_driver_inicializar:
    push rbx
    push rcx
    push rdx

    mov [mouse_limites_x], ebx
    mov [mouse_limites_y], ecx
    mov eax, ebx
    shr eax, 1
    mov [mouse_x], eax
    mov eax, ecx
    shr eax, 1
    mov [mouse_y], eax
    mov byte [mouse_botoes], 0
    mov byte [mouse_pacote_indice], 0
    mov byte [mouse_alterado], 0
    mov qword [mouse_buf_inicio], 0
    mov qword [mouse_buf_fim], 0
    mov qword [mouse_buf_qtd], 0

    ; Habilitar porta AUX
    mov al, 0xA8
    call mouse_enviar_comando_controlador

    ; Ler config
    call mouse_esperar_entrada_vazia
    mov al, 0x20
    out 0x64, al
    call mouse_ler_dado
    jc .erro

    ; habilitar IRQ12 (bit1) e manter IRQ1 (bit0)
    or al, 0x03
    mov bl, al

    call mouse_esperar_entrada_vazia
    mov al, 0x60
    out 0x64, al
    call mouse_esperar_entrada_vazia
    mov al, bl
    out 0x60, al

    call mouse_drenar_buffer

    ; mascarar IRQ12 durante sequência de comandos/ACKs
    call mouse_pic_irq12_mascarar

    ; Reset
    mov al, 0xFF
    call mouse_enviar_para_mouse
    jc .sem_mouse
    call mouse_ler_resposta_mouse
    call mouse_ler_resposta_mouse

    mov al, 0xF6
    call mouse_enviar_para_mouse
    mov al, 0xF4
    call mouse_enviar_para_mouse

    call mouse_drenar_buffer
    mov byte [mouse_disponivel], 1
    mov qword [mouse_buf_inicio], 0
    mov qword [mouse_buf_fim], 0
    mov qword [mouse_buf_qtd], 0
    call mouse_pic_irq12_desmascarar
    xor rax, rax
    pop rdx
    pop rcx
    pop rbx
    ret

.sem_mouse:
    mov al, 0xF6
    call mouse_enviar_para_mouse
    mov al, 0xF4
    call mouse_enviar_para_mouse
    call mouse_drenar_buffer
    mov byte [mouse_disponivel], 1
    mov qword [mouse_buf_inicio], 0
    mov qword [mouse_buf_fim], 0
    mov qword [mouse_buf_qtd], 0
    call mouse_pic_irq12_desmascarar
    xor rax, rax
    pop rdx
    pop rcx
    pop rbx
    ret

.erro:
    mov byte [mouse_disponivel], 0
    mov rax, 1
    pop rdx
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; mouse_driver_finalizar
; ------------------------------------------------------------
mouse_driver_finalizar:
    push rax
    push rbx

    cmp byte [mouse_disponivel], 0
    je .fim

    call mouse_pic_irq12_mascarar
    mov al, 0xF5
    call mouse_enviar_para_mouse
    call mouse_drenar_buffer

    ; desabilitar IRQ12 no config, manter IRQ1
    call mouse_esperar_entrada_vazia
    mov al, 0x20
    out 0x64, al
    call mouse_ler_dado
    jc .sem_cfg
    and al, 0xFD
    or  al, 0x01
    mov bl, al
    call mouse_esperar_entrada_vazia
    mov al, 0x60
    out 0x64, al
    call mouse_esperar_entrada_vazia
    mov al, bl
    out 0x60, al
.sem_cfg:

    mov al, 0xA7
    call mouse_enviar_comando_controlador

    mov byte [mouse_disponivel], 0
    mov byte [mouse_pacote_indice], 0
    mov qword [mouse_buf_inicio], 0
    mov qword [mouse_buf_fim], 0
    mov qword [mouse_buf_qtd], 0

.fim:
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; PIC IRQ12 mask helpers
; ------------------------------------------------------------
mouse_pic_irq12_mascarar:
    push rax
    in al, 0xA1
    or al, 0x10
    out 0xA1, al
    pop rax
    ret

mouse_pic_irq12_desmascarar:
    push rax
    in al, 0xA1
    and al, 0xEF
    out 0xA1, al
    pop rax
    ret

; ------------------------------------------------------------
; mouse_processar_pacotes
; Consome bytes do buffer e atualiza estado (chamado no núcleo)
; ------------------------------------------------------------
mouse_processar_pacotes:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi

    cmp byte [mouse_disponivel], 0
    je .fim

    mov rcx, 128
.loop:
    cmp rcx, 0
    je .fim
    dec rcx

    call mouse_kernel_ler_byte
    cmp ah, 0
    je .fim
    mov bl, al

    movzx esi, byte [mouse_pacote_indice]
    cmp esi, 0
    je .b0
    cmp esi, 1
    je .b1
    jmp .b2

.b0:
    test bl, 0x08
    jz .loop
    test bl, 0xC0
    jnz .loop
    mov [mouse_pacote + 0], bl
    mov byte [mouse_pacote_indice], 1
    jmp .loop
.b1:
    mov [mouse_pacote + 1], bl
    mov byte [mouse_pacote_indice], 2
    jmp .loop
.b2:
    mov [mouse_pacote + 2], bl
    mov byte [mouse_pacote_indice], 0

    mov al, [mouse_pacote + 0]
    mov [mouse_botoes], al
    and byte [mouse_botoes], 0x07

    ; dx
    movzx eax, byte [mouse_pacote + 1]
    mov dl, [mouse_pacote + 0]
    test dl, 0x10
    jz .dx_ok
    or eax, 0xFFFFFF00
.dx_ok:
    movsxd rax, eax
    movsxd rbx, dword [mouse_x]
    add rbx, rax
    cmp rbx, 0
    jge .x_min
    xor rbx, rbx
.x_min:
    mov eax, [mouse_limites_x]
    cmp eax, 0
    je .x_max
    dec eax
    cmp rbx, rax
    jle .x_max
    movsxd rbx, eax
.x_max:
    mov [mouse_x], ebx

    ; dy
    movzx eax, byte [mouse_pacote + 2]
    mov dl, [mouse_pacote + 0]
    test dl, 0x20
    jz .dy_ok
    or eax, 0xFFFFFF00
.dy_ok:
    movsxd rax, eax
    neg rax
    movsxd rbx, dword [mouse_y]
    add rbx, rax
    cmp rbx, 0
    jge .y_min
    xor rbx, rbx
.y_min:
    mov eax, [mouse_limites_y]
    cmp eax, 0
    je .y_max
    dec eax
    cmp rbx, rax
    jle .y_max
    movsxd rbx, eax
.y_max:
    mov [mouse_y], ebx

    mov byte [mouse_alterado], 1
    jmp .loop

.fim:
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; mouse_obter_estado
; Entrada: RBX = ponteiro para struct no espaço do usuário
; struct: i32 x, i32 y, u8 botoes, u8 alterado, u8 disponivel, u8 reservado
; ------------------------------------------------------------
mouse_obter_estado:
    push rax
    push rbx
    push rdi

    call mouse_processar_pacotes

    mov rdi, rbx
    mov eax, [mouse_x]
    mov [rdi + 0], eax
    mov eax, [mouse_y]
    mov [rdi + 4], eax
    mov al, [mouse_botoes]
    mov [rdi + 8], al
    mov al, [mouse_alterado]
    mov [rdi + 9], al
    mov al, [mouse_disponivel]
    mov [rdi + 10], al
    mov byte [rdi + 11], 0

    ; limpa flag de alterado após leitura
    mov byte [mouse_alterado], 0

    pop rdi
    pop rbx
    pop rax
    ret
