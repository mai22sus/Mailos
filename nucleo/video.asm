; ============================================================
; Módulo de vídeo (texto VGA 80x25)
; Acesso exclusivo pelo núcleo; terminal usa chamadas de sistema.
; ============================================================

LARGURA_TELA equ 80
ALTURA_TELA  equ 25
ENDERECO_VIDEO equ 0xB8000
COR_PADRAO equ 0x07

cursor_linha:   db 0
cursor_coluna:  db 0
cor_atual:      db COR_PADRAO

; ------------------------------------------------------------
; video_inicializar: limpa a tela e posiciona cursor
; ------------------------------------------------------------
video_inicializar:
    push rax
    push rcx
    push rdi

    mov byte [cursor_linha], 0
    mov byte [cursor_coluna], 0
    mov byte [cor_atual], COR_PADRAO

    mov rdi, ENDERECO_VIDEO
    mov rcx, LARGURA_TELA * ALTURA_TELA
    mov ah, [cor_atual]
    mov al, ' '
.limpar:
    mov [rdi], ax
    add rdi, 2
    dec rcx
    jnz .limpar

    call video_atualizar_cursor_hardware

    pop rdi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; video_escrever_caractere
; Entrada: AL = caractere
; ------------------------------------------------------------
video_escrever_caractere:
    push rax
    push rbx
    push rcx
    push rdx
    push rdi

    cmp al, 10
    je .nova_linha
    cmp al, 13
    je .retorno_carro
    cmp al, 8
    je .retrocesso

    ; caractere normal
    movzx rdi, byte [cursor_linha]
    imul rdi, LARGURA_TELA
    movzx rbx, byte [cursor_coluna]
    add rdi, rbx
    shl rdi, 1
    add rdi, ENDERECO_VIDEO

    mov ah, [cor_atual]
    mov [rdi], ax

    inc byte [cursor_coluna]
    cmp byte [cursor_coluna], LARGURA_TELA
    jb .fim

.nova_linha:
    mov byte [cursor_coluna], 0
    inc byte [cursor_linha]
    cmp byte [cursor_linha], ALTURA_TELA
    jb .fim
    call video_rolar_tela
    jmp .fim

.retorno_carro:
    mov byte [cursor_coluna], 0
    jmp .fim

.retrocesso:
    cmp byte [cursor_coluna], 0
    je .fim
    dec byte [cursor_coluna]
    ; apagar caractere
    movzx rdi, byte [cursor_linha]
    imul rdi, LARGURA_TELA
    movzx rbx, byte [cursor_coluna]
    add rdi, rbx
    shl rdi, 1
    add rdi, ENDERECO_VIDEO
    mov ah, [cor_atual]
    mov al, ' '
    mov [rdi], ax
    jmp .fim

.fim:
    call video_atualizar_cursor_hardware
    pop rdi
    pop rdx
    pop rcx
    pop rbx
    pop rax
    ret

; ------------------------------------------------------------
; video_escrever_texto
; Entrada: RSI = ponteiro para string terminada em 0
; ------------------------------------------------------------
video_escrever_texto:
    push rax
    push rsi
.loop:
    lodsb
    cmp al, 0
    je .fim
    call video_escrever_caractere
    jmp .loop
.fim:
    pop rsi
    pop rax
    ret

; ------------------------------------------------------------
; video_escrever_texto_tamanho
; Entrada: RSI = ponteiro, RCX = tamanho
; ------------------------------------------------------------
video_escrever_texto_tamanho:
    push rax
    push rcx
    push rsi
.loop:
    cmp rcx, 0
    je .fim
    lodsb
    call video_escrever_caractere
    dec rcx
    jmp .loop
.fim:
    pop rsi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; video_rolar_tela
; ------------------------------------------------------------
video_rolar_tela:
    push rax
    push rcx
    push rsi
    push rdi

    mov rdi, ENDERECO_VIDEO
    mov rsi, ENDERECO_VIDEO + (LARGURA_TELA * 2)
    mov rcx, LARGURA_TELA * (ALTURA_TELA - 1)
.copiar:
    mov ax, [rsi]
    mov [rdi], ax
    add rsi, 2
    add rdi, 2
    dec rcx
    jnz .copiar

    ; limpar última linha
    mov rcx, LARGURA_TELA
    mov ah, [cor_atual]
    mov al, ' '
.limpar_ultima:
    mov [rdi], ax
    add rdi, 2
    dec rcx
    jnz .limpar_ultima

    mov byte [cursor_linha], ALTURA_TELA - 1
    mov byte [cursor_coluna], 0

    pop rdi
    pop rsi
    pop rcx
    pop rax
    ret

; ------------------------------------------------------------
; video_atualizar_cursor_hardware
; ------------------------------------------------------------
video_atualizar_cursor_hardware:
    push rax
    push rbx
    push rdx

    movzx ax, byte [cursor_linha]
    mov bl, LARGURA_TELA
    mul bl
    movzx bx, byte [cursor_coluna]
    add ax, bx
    mov bx, ax

    ; porta 0x3D4/0x3D5
    mov dx, 0x3D4
    mov al, 0x0F
    out dx, al
    mov dx, 0x3D5
    mov al, bl
    out dx, al

    mov dx, 0x3D4
    mov al, 0x0E
    out dx, al
    mov dx, 0x3D5
    mov al, bh
    out dx, al

    pop rdx
    pop rbx
    pop rax
    ret
