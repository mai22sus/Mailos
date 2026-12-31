; ============================================================
; Módulo de teclado
; Recebe scancodes do IRQ1, converte para ASCII e armazena em buffer.
; ============================================================

TAMANHO_BUFFER_TECLADO equ 128

buffer_teclado:      times TAMANHO_BUFFER_TECLADO db 0
buffer_inicio:       dq 0
buffer_fim:          dq 0
buffer_quantidade:   dq 0

tecla_shift_ativa:   db 0
tecla_estendida:     db 0

teclado_inicializar:
    push rax
    push rcx
    push rdx

    mov qword [buffer_inicio], 0
    mov qword [buffer_fim], 0
    mov qword [buffer_quantidade], 0
    mov byte [tecla_shift_ativa], 0
    mov byte [tecla_estendida], 0

    ; Limpar buffer do controlador de teclado (descartar bytes pendentes)
    mov rcx, 16
.limpar:
    in al, 0x64
    test al, 1
    jz .fim
    in al, 0x60
    loop .limpar
.fim:
    pop rdx
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; teclado_tratar_scancode
; Entrada: BL = scancode
; Chamado pelo ISR IRQ1
; ------------------------------------------------------------
teclado_tratar_scancode:
    push rax
    push rbx
    push rcx
    push rdx
    push rsi

    mov al, bl
    cmp al, 0xE0
    jne .nao_ext
    mov byte [tecla_estendida], 1
    jmp .fim
.nao_ext:

    ; tecla liberada?
    test al, 0x80
    jnz .tecla_liberada

    ; tecla pressionada
    cmp al, 0x2A        ; shift esquerdo
    je .shift_press
    cmp al, 0x36        ; shift direito
    je .shift_press

    ; setas estendidas
    cmp byte [tecla_estendida], 1
    jne .normal
    mov byte [tecla_estendida], 0
    cmp al, 0x48
    je .seta_cima
    cmp al, 0x50
    je .seta_baixo
    cmp al, 0x4B
    je .seta_esq
    cmp al, 0x4D
    je .seta_dir
    jmp .fim
.seta_cima:
    mov al, 128
    call teclado_buffer_colocar
    jmp .fim
.seta_baixo:
    mov al, 129
    call teclado_buffer_colocar
    jmp .fim
.seta_esq:
    mov al, 130
    call teclado_buffer_colocar
    jmp .fim
.seta_dir:
    mov al, 131
    call teclado_buffer_colocar
    jmp .fim

.normal:
    ; converter scancode para ASCII
    call teclado_scancode_para_ascii
    cmp al, 0
    je .fim
    call teclado_buffer_colocar
    jmp .fim

.shift_press:
    mov byte [tecla_shift_ativa], 1
    jmp .fim

.tecla_liberada:
    and al, 0x7F
    cmp byte [tecla_estendida], 1
    jne .rel_normal
    mov byte [tecla_estendida], 0
    jmp .fim
.rel_normal:
    cmp al, 0x2A
    je .shift_solto
    cmp al, 0x36
    je .shift_solto
    jmp .fim

.shift_solto:
    mov byte [tecla_shift_ativa], 0

.fim:
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; teclado_scancode_para_ascii
; Entrada: AL = scancode
; Saída: AL = ASCII (0 se não mapeado)
; ------------------------------------------------------------
teclado_scancode_para_ascii:
    push rbx
    push rsi

    movzx ebx, al
    cmp bl, 0x39
    ja .sem_mapa

    cmp byte [tecla_shift_ativa], 1
    je .usar_shift

    mov rsi, mapa_scancode_normal
    mov al, [rsi + rbx]
    jmp .ok

.usar_shift:
    mov rsi, mapa_scancode_shift
    mov al, [rsi + rbx]
    jmp .ok

.sem_mapa:
    xor al, al
.ok:
    pop rsi
    pop rbx
    ret

; ------------------------------------------------------------
; teclado_buffer_colocar
; Entrada: AL = caractere
; ------------------------------------------------------------
teclado_buffer_colocar:
    push rbx
    push rcx

    mov rcx, [buffer_quantidade]
    cmp rcx, TAMANHO_BUFFER_TECLADO
    jae .cheio

    mov rbx, [buffer_fim]
    mov [buffer_teclado + rbx], al
    inc rbx
    cmp rbx, TAMANHO_BUFFER_TECLADO
    jb .sem_wrap
    xor rbx, rbx
.sem_wrap:
    mov [buffer_fim], rbx
    inc qword [buffer_quantidade]

.cheio:
    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; teclado_ler_caractere
; Saída: AL = caractere (bloqueante)
; ------------------------------------------------------------
teclado_ler_caractere:
    push rbx
    push rcx

.esperar:
    mov rcx, [buffer_quantidade]
    cmp rcx, 0
    jne .tem
    sti
    hlt
    jmp .esperar
.tem:
    mov rbx, [buffer_inicio]
    mov al, [buffer_teclado + rbx]
    inc rbx
    cmp rbx, TAMANHO_BUFFER_TECLADO
    jb .sem_wrap
    xor rbx, rbx
.sem_wrap:
    mov [buffer_inicio], rbx
    dec qword [buffer_quantidade]

    pop rcx
    pop rbx
    ret

; ------------------------------------------------------------
; teclado_ha_tecla
; Saída: AL = 1 se há tecla, 0 se não
; ------------------------------------------------------------
teclado_ha_tecla:
    mov rax, [buffer_quantidade]
    cmp rax, 0
    je .nao
    mov al, 1
    ret
.nao:
    xor al, al
    ret

; Mapas de scancode (set 1) - básico US
mapa_scancode_normal:
    db 0,  27, '1','2','3','4','5','6','7','8','9','0','-','=', 8,  9
    db 'q','w','e','r','t','y','u','i','o','p','[',']', 10, 0
    db 'a','s','d','f','g','h','j','k','l',';', 39, 96, 0, 92
    db 'z','x','c','v','b','n','m',',','.','/', 0, '*', 0, ' '
    db 0

mapa_scancode_shift:
    db 0,  27, '!','@','#','$','%','^','&','*','(',')','_','+', 8,  9
    db 'Q','W','E','R','T','Y','U','I','O','P','{','}', 10, 0
    db 'A','S','D','F','G','H','J','K','L',':','"','~', 0,'|'
    db 'Z','X','C','V','B','N','M','<','>','?', 0, '*', 0, ' '
    db 0
